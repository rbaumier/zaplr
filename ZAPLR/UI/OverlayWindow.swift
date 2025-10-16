import SwiftUI
import AppKit
import Combine

class OverlayWindow: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 500),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        self.isFloatingPanel = true
        self.level = .floating  // Level 3 - above highlights
        self.backgroundColor = .clear
        self.isOpaque = false
        self.hasShadow = true
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Center on screen
        self.center()
        debugLog("🪟 Overlay window level: \(self.level.rawValue)")
    }

    // Override to allow the panel to become key window and receive keyboard input
    override var canBecomeKey: Bool {
        return true
    }

    override var canBecomeMain: Bool {
        return false
    }
}

class OverlayWindowController: NSObject, ObservableObject {
    private var window: OverlayWindow?
    private var hostingView: NSHostingView<MainContentView>?
    private var clickOutsideMonitor: Any?

    @Published var searchQuery: String = ""
    @Published var results: [SearchResult] = []
    @Published var selectedIndex: Int = 0
    @Published var currentError: AccessibilityError?
    @Published var isVisible: Bool = false

    private let extractor = AccessibilityExtractor()
    private let matcher = FuzzyMatcher()
    private var allElements: [UIElement] = []
    private lazy var highlightRenderer: HighlightRenderer = {
        return HighlightRenderer()
    }()
    private var cancellables = Set<AnyCancellable>()
    // Changed from private to internal so ZAPLRApp can access it for logging and preservation
    internal var currentTargetApp: NSRunningApplication?

    var onElementSelected: ((UIElement, Bool) -> Void)?

    override init() {
        super.init()

        // React to search query changes
        $searchQuery
            .debounce(for: .milliseconds(10), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateResults()
            }
            .store(in: &cancellables)

        // React to selected index changes
        $selectedIndex
            .sink { [weak self] _ in
                self?.updateHighlights()
            }
            .store(in: &cancellables)
    }

    func show(targetApp: NSRunningApplication? = nil) {
        debugLog("📂 OverlayWindow.show() called")
        debugLog("   targetApp param: \(targetApp?.bundleIdentifier ?? "nil")")
        debugLog("   currentTargetApp: \(currentTargetApp?.bundleIdentifier ?? "nil")")
        debugLog("   isVisible: \(isVisible)")

        // If already visible, clear search and rescan
        if isVisible {
            debugLog("   → Rescan path (already visible)")
            searchQuery = ""

            // Force a fresh extraction (bypass cache)
            extractor.invalidateCache()

            // Use stored target app - DON'T recapture frontmost (that's Zaplr now!)
            let targetForRescan = currentTargetApp ?? targetApp

            if targetForRescan == nil {
                debugLog("⚠️ No target app available for rescan!")
            } else {
                debugLog("🎯 Rescanning app: \(targetForRescan?.bundleIdentifier ?? "unknown")")
            }

            // Extract elements again
            Task {
                let result = await extractor.extractElements(targetApp: targetForRescan)

                switch result {
                case .success(let elements):
                    await MainActor.run {
                        self.currentError = nil
                        self.allElements = elements
                        debugLog("🔄 Rescanned: \(elements.count) elements found from \(targetForRescan?.bundleIdentifier ?? "unknown")")
                        self.updateResults()
                    }
                case .failure(let error):
                    await MainActor.run {
                        self.currentError = error
                    }
                }
            }

            return
        }

        isVisible = true

        // Store the target app for future rescans
        currentTargetApp = targetApp

        if window == nil {
            createWindow()
        }

        // Center window on screen
        centerWindow()

        // Show window immediately (even if loading)
        window?.makeKeyAndOrderFront(nil)

        // Force the window to become key and activate the app
        NSApp.activate(ignoringOtherApps: true)

        // Install click outside monitor to close overlay
        installClickOutsideMonitor()

        // Extract elements (will use cache if available)
        Task {
            let startTime = Date()
            let result = await extractor.extractElements(targetApp: targetApp)
            let extractionTime = Date().timeIntervalSince(startTime)

            print("Element extraction took: \(extractionTime * 1000)ms")

            switch result {
            case .success(let elements):
                await MainActor.run {
                    self.currentError = nil
                    self.allElements = elements
                    print("Extracted \(elements.count) elements")
                    self.updateResults()
                }
            case .failure(let error):
                await MainActor.run {
                    self.currentError = error
                }
            }
        }
    }

    private func centerWindow() {
        guard let window = window, let screen = NSScreen.main else { return }

        // Fixed overlay size - centered on screen
        let overlayWidth: CGFloat = 600
        let overlayHeight: CGFloat = 500

        let screenFrame = screen.visibleFrame
        let x = screenFrame.midX - overlayWidth / 2
        let y = screenFrame.midY - overlayHeight / 2

        window.setFrame(NSRect(x: x, y: y, width: overlayWidth, height: overlayHeight), display: true)
    }

    private func installClickOutsideMonitor() {
        // Remove existing monitor if any
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
        }

        // Monitor for mouse clicks outside the overlay window
        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self = self, let window = self.window else { return }

            // Get click location in screen coordinates
            let clickLocation = NSEvent.mouseLocation

            // Convert to window coordinates
            let windowFrame = window.frame

            // Check if click is outside window bounds
            if !windowFrame.contains(clickLocation) {
                debugLog("👆 Click outside overlay detected, closing")
                self.hide()
            }
        }
    }

    private func createWindow() {
        window = OverlayWindow()

        let mainView = MainContentView(controller: self)

        hostingView = NSHostingView(rootView: mainView)
        window?.contentView = hostingView
    }

    func openAccessibilityPreferences() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    func hide() {
        isVisible = false
        window?.orderOut(nil)
        highlightRenderer.hide()

        // Remove click monitor
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }

        // Clear search and results
        searchQuery = ""
        results = []
        allElements = []

        // DON'T clear currentTargetApp - preserve it for next hotkey press
    }

    func updateResults() {
        let candidates = allElements.map { $0.searchableText }
        // No limit - show all matches
        let matches = matcher.match(query: searchQuery, candidates: candidates, limit: allElements.count)

        debugLog("🔍 updateResults() - \(matches.count) matches from \(allElements.count) elements")

        // Track which allElements indices we've already used to handle duplicates
        var usedIndices = Set<Int>()

        results = matches.compactMap { matchResult in
            // Find the NEXT unused element with this text
            for (index, element) in allElements.enumerated() {
                if !usedIndices.contains(index) && element.searchableText == matchResult.text {
                    usedIndices.insert(index)
                    debugLog("  Match '\(matchResult.text)' -> element[\(index)] at frame \(element.frame)")
                    return SearchResult(element: element, score: matchResult.score, matchedIndices: matchResult.matchedIndices)
                }
            }
            debugLog("  ⚠️ No unused element found for match '\(matchResult.text)'")
            return nil
        }

        // Best match is at index 0 and should be selected by default
        // Always reset selection to 0 (best match) when results change
        if !results.isEmpty {
            selectedIndex = 0
        } else {
            selectedIndex = 0
        }

        // Update highlights
        updateHighlights()
    }

    private func updateHighlights() {
        print("🎨 updateHighlights() called - \(results.count) results, selectedIndex: \(selectedIndex)")
        debugLog("🎨 updateHighlights() - \(results.count) results")
        var highlights: [HighlightRenderer.Highlight] = []

        for (index, result) in results.enumerated() {
            let isSelected = index == selectedIndex
            // All highlights are yellow, selected one has thicker border
            let lineWidth: CGFloat = isSelected ? 3.0 : 2.0

            // LOG: Element details
            debugLog("  Result[\(index)]: '\(result.element.title)' at frame \(result.element.frame)")

            // Generate keyboard shortcut label
            // Cmd+1-9 (indices 0-8)
            // Cmd+A-Z (indices 9-34)
            // Cmd+AA, Cmd+AB, ... Cmd+AZ (indices 35-60)
            // Cmd+BA, Cmd+BB, ... Cmd+BZ (indices 61-86)
            // etc.
            let label: String?
            if index < 9 {
                // Cmd+1 through Cmd+9
                label = "⌘\(index + 1)"
            } else if index < 35 {
                // Cmd+A through Cmd+Z
                let letters = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
                               "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
                let letterIndex = index - 9
                label = "⌘\(letters[letterIndex])"
            } else {
                // Cmd+AA, Cmd+AB, ... (double letters)
                let letters = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
                               "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
                let doubleLetterIndex = index - 35
                let firstLetter = letters[doubleLetterIndex / 26]
                let secondLetter = letters[doubleLetterIndex % 26]
                label = "⌘\(firstLetter)\(secondLetter)"
            }

            print("  Highlight \(index): frame=\(result.element.frame), selected=\(isSelected)")

            highlights.append(HighlightRenderer.Highlight(
                frame: result.element.frame,
                red: 1.0,      // Yellow color
                green: 0.8,
                blue: 0.0,
                alpha: 0.9,
                lineWidth: lineWidth,
                connectionStart: .zero,  // Not used anymore
                connectionEnd: .zero,    // Not used anymore
                label: label
            ))
        }

        debugLog("  Total highlights: \(highlights.count)")
        print("  Total highlights: \(highlights.count)")
        if highlights.isEmpty {
            print("  -> Hiding highlights (empty)")
            highlightRenderer.hide()
        } else {
            print("  -> Showing \(highlights.count) highlights")
            highlightRenderer.show(highlights: highlights)
        }
    }

    func selectElement(_ result: SearchResult, keepOpen: Bool) {
        onElementSelected?(result.element, keepOpen)
        if !keepOpen {
            hide()
        }
    }

    func moveSelection(by offset: Int) {
        guard !results.isEmpty else { return }
        selectedIndex = (selectedIndex + offset + results.count) % results.count
        updateHighlights()
    }
}

struct MainContentView: View {
    @ObservedObject var controller: OverlayWindowController

    var body: some View {
        Group {
            if let error = controller.currentError {
                ErrorView(
                    error: error,
                    onOpenPreferences: {
                        controller.openAccessibilityPreferences()
                    },
                    onRetry: {
                        controller.show()
                    }
                )
            } else {
                SearchView(
                    searchQuery: $controller.searchQuery,
                    results: $controller.results,
                    selectedIndex: $controller.selectedIndex,
                    onSelect: { result in
                        controller.selectElement(result, keepOpen: false)
                    },
                    onCancel: {
                        controller.hide()
                    }
                )
            }
        }
    }
}
