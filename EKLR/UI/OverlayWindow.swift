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
        self.level = .floating
        self.backgroundColor = .clear
        self.isOpaque = false
        self.hasShadow = true
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Center on screen
        self.center()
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

    @Published var searchQuery: String = ""
    @Published var results: [SearchResult] = []
    @Published var selectedIndex: Int = 0
    @Published var currentError: AccessibilityError?

    private let extractor = AccessibilityExtractor()
    private let matcher = FuzzyMatcher()
    private var allElements: [UIElement] = []
    private lazy var highlightRenderer: HighlightRenderer = {
        return HighlightRenderer()
    }()
    private var cancellables = Set<AnyCancellable>()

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

    func show() {
        if window == nil {
            createWindow()
        }

        // Show window immediately (even if loading)
        window?.makeKeyAndOrderFront(nil)

        // Force the window to become key and activate the app
        NSApp.activate(ignoringOtherApps: true)

        // Give focus to the text field after a short delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.window?.makeFirstResponder(self?.window?.contentView)
        }

        // Extract elements (will use cache if available)
        Task {
            let startTime = Date()
            let result = await extractor.extractElements()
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
        window?.orderOut(nil)
        highlightRenderer.hide()
        searchQuery = ""
        results = []
        selectedIndex = 0
        allElements = []
    }

    func updateResults() {
        let candidates = allElements.map { $0.searchableText }
        let matches = matcher.match(query: searchQuery, candidates: candidates, limit: 10)

        results = matches.compactMap { matchResult in
            if let element = allElements.first(where: { $0.searchableText == matchResult.text }) {
                return SearchResult(element: element, score: matchResult.score, matchedIndices: matchResult.matchedIndices)
            }
            return nil
        }

        if selectedIndex >= results.count {
            selectedIndex = max(0, results.count - 1)
        }

        // Update highlights
        updateHighlights()
    }

    private func updateHighlights() {
        var highlights: [HighlightRenderer.Highlight] = []

        for (index, result) in results.enumerated() {
            let isSelected = index == selectedIndex
            let color: NSColor = isSelected ? .systemBlue : .gray
            let lineWidth: CGFloat = isSelected ? 3.0 : 1.0

            // Calculate connection point from overlay window to element
            let overlayCenter = window?.frame.midPoint ?? CGPoint.zero
            let elementCenter = CGPoint(
                x: result.element.frame.midX,
                y: result.element.frame.midY
            )

            highlights.append(HighlightRenderer.Highlight(
                frame: result.element.frame,
                color: color,
                lineWidth: lineWidth,
                connectionStart: overlayCenter,
                connectionEnd: elementCenter
            ))
        }

        if highlights.isEmpty {
            highlightRenderer.hide()
        } else {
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
