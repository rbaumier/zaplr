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
    private var targetWindowFrame: CGRect?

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
        // If already visible, just clear the search input and return
        if isVisible {
            searchQuery = ""
            // Reset to show all elements
            updateResults()
            return
        }

        isVisible = true

        if window == nil {
            createWindow()
        }

        // Position window at bottom of focused window (fzf style)
        positionWindowAtBottom(targetApp: targetApp)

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

    private func positionWindowAtBottom(targetApp: NSRunningApplication?) {
        guard let window = window else { return }

        // Get the focused window's frame using Accessibility API
        if let app = targetApp {
            let pid = app.processIdentifier
            let appElement = AXUIElementCreateApplication(pid)

            // Get focused window
            var focusedWindowValue: AnyObject?
            let result = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedWindowValue)

            if result == .success, let focusedWindow = focusedWindowValue {
                // Get window position
                var positionValue: AnyObject?
                AXUIElementCopyAttributeValue(focusedWindow as! AXUIElement, kAXPositionAttribute as CFString, &positionValue)

                // Get window size
                var sizeValue: AnyObject?
                AXUIElementCopyAttributeValue(focusedWindow as! AXUIElement, kAXSizeAttribute as CFString, &sizeValue)

                if let positionValue = positionValue, let sizeValue = sizeValue {
                    var point = CGPoint.zero
                    var size = CGSize.zero

                    AXValueGetValue(positionValue as! AXValue, .cgPoint, &point)
                    AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)

                    targetWindowFrame = CGRect(origin: point, size: size)
                }
            }
        }

        // Use target window frame or default to screen
        let frame: CGRect
        if let targetFrame = targetWindowFrame {
            frame = targetFrame
        } else if let screen = NSScreen.main {
            frame = screen.visibleFrame
        } else {
            return
        }

        // Fixed overlay height - takes full window height
        let overlayHeight = frame.height
        let overlayWidth = frame.width

        // Position at bottom of target window
        let x = frame.minX
        let y = frame.minY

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
    }

    func updateResults() {
        let candidates = allElements.map { $0.searchableText }
        // Limit to 30 results for display
        let matches = matcher.match(query: searchQuery, candidates: candidates, limit: 30)

        results = matches.compactMap { matchResult in
            if let element = allElements.first(where: { $0.searchableText == matchResult.text }) {
                return SearchResult(element: element, score: matchResult.score, matchedIndices: matchResult.matchedIndices)
            }
            return nil
        }

        // Best match is at index 0 and should be selected by default
        // Visually it appears at bottom (closest to input) because list is reversed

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
        var highlights: [HighlightRenderer.Highlight] = []

        for (index, result) in results.enumerated() {
            let isSelected = index == selectedIndex
            // All highlights are yellow, selected one has thicker border
            let lineWidth: CGFloat = isSelected ? 3.0 : 2.0

            // Generate keyboard shortcut label
            let label: String?
            if index < 9 {
                label = "⌘\(index + 1)"
            } else if index < 35 {
                let letters = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
                               "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
                let letterIndex = index - 9
                label = letterIndex < letters.count ? "⌘\(letters[letterIndex])" : nil
            } else {
                label = nil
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
