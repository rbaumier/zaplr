import SwiftUI
import AppKit

class OverlayWindow: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 500),
            styleMask: [.nonactivatingPanel, .borderless],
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
}

class OverlayWindowController: NSObject, ObservableObject {
    private var window: OverlayWindow?
    private var hostingView: NSHostingView<SearchViewWrapper>?

    @Published var searchQuery: String = ""
    @Published var results: [SearchResult] = []
    @Published var selectedIndex: Int = 0

    private let extractor = AccessibilityExtractor()
    private let matcher = FuzzyMatcher()
    private var allElements: [UIElement] = []

    var onElementSelected: ((UIElement, Bool) -> Void)?

    func show() {
        if window == nil {
            window = OverlayWindow()

            let searchView = SearchViewWrapper(controller: self)

            hostingView = NSHostingView(rootView: searchView)
            window?.contentView = hostingView
        }

        // Extract elements
        Task {
            let result = await extractor.extractElements()
            switch result {
            case .success(let elements):
                await MainActor.run {
                    self.allElements = elements
                    self.updateResults()
                    self.window?.makeKeyAndOrderFront(nil)
                }
            case .failure(let error):
                print("Failed to extract elements: \(error)")
            }
        }
    }

    func hide() {
        window?.orderOut(nil)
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
    }
}

struct SearchViewWrapper: View {
    @ObservedObject var controller: OverlayWindowController

    var body: some View {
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
