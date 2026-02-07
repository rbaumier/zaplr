import SwiftUI
import AppKit
import Observation

// MARK: - Search Input Window

class SearchInputWindow: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 500),
            styleMask: [.borderless],  // REMOVED .nonactivatingPanel to allow activation
            backing: .buffered,
            defer: false
        )

        self.isFloatingPanel = false  // CHANGED to false to allow app activation
        self.level = .floating  // Level 3 - above highlights
        self.backgroundColor = .clear
        self.isOpaque = false
        self.hasShadow = true
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Set accessibility identifier for testing
        self.setAccessibilityIdentifier("search_input_window")

        // Center on screen
        self.center()
    }

    // Override to allow the panel to become key window and receive keyboard input
    override var canBecomeKey: Bool {
        return true
    }

    override var canBecomeMain: Bool {
        return true  // CHANGED to true to allow app activation
    }
}

@MainActor @Observable
class SearchInputWindowController: NSObject {
    private let windowManager = OverlayWindowManager()

    // SwiftUI bindings
    var searchQuery: String = ""
    var results: [SearchResult] = []

    // WARNING: State duplication - selectedIndex also exists in:
    // - HighlightRenderer.currentSelectedIndex (for rendering)
    // - Rust StateMachine (future single source of truth)
    // TODO: Consolidate to Rust StateMachine as single source of truth
    var selectedIndex: Int = 0

    var filterMode: FilterMode = .all

    // For contextual search: remember the parent element index when user types space
    private var contextParentIndex: Int = 0

    // State management
    var currentError: AccessibilityError?
    var isVisible: Bool = false
    var isLoading: Bool = false

    /// Whether animations should be used (respects system Reduce Motion preference)
    private var shouldAnimate: Bool {
        !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    // Services
    private let searchService: ElementSearchService
    private let highlightCoordinator: HighlightCoordinator
    internal weak var clickHandler: ClickHandler?

    // Changed from private to internal so ZaplrApp can access it for logging and preservation
    internal var currentTargetApp: NSRunningApplication?
    private var lastBundleID: String?

    internal var shortcutStartIndex: Int {
        return 0
    }

    private var allElements: [UIElement] {
        return searchService.allElements
    }

    var onElementSelected: ((UIElement, ClickType, Bool) -> Void)?
    var onPreferencesRequested: (() -> Void)?

    override init() {
        // Initialize services
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        self.searchService = ElementSearchService(coordinator: coordinator)
        self.highlightCoordinator = HighlightCoordinator()

        super.init()
    }

    func prewarmWindow() {
        // Create window if not exists
        if windowManager.window == nil {
            windowManager.createWindow(controller: self)
        }
    }

    func show(targetApp: NSRunningApplication? = nil) {
        // Set accessibility value to indicate window is shown
        windowManager.setAccessibilityShown()

        // Determine target app for this show() call
        let targetForExtraction = targetApp ?? NSWorkspace.shared.frontmostApplication
        let newBundleID = targetForExtraction?.bundleIdentifier

        // Track if target app changed
        if lastBundleID != newBundleID {
            lastBundleID = newBundleID
        }

        // If already visible, clear search and rescan
        if isVisible {
            handleRescan(targetApp: targetApp)
            return
        }

        prepareOverlayShow(targetApp: targetApp)
        showAndActivateWindow()
        performAsyncExtraction(targetApp: targetApp)
    }

    func openAccessibilityPreferences() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }

    /// Handle rescan when overlay is already visible
    private func handleRescan(targetApp: NSRunningApplication?) {
        searchQuery = ""
        results = []

        // Force a fresh extraction (bypass cache)
        searchService.invalidateCache()

        // Use stored target app - DON'T recapture frontmost (that's Zaplr now!)
        let targetForRescan = currentTargetApp ?? targetApp

        // Target app validation - silently fail if none available
        if targetForRescan == nil {
            return
        }

        // Extract and filter elements using coordinator
        Task {
            let result = await searchService.extractAndFilter(targetApp: targetForRescan, filterMode: filterMode)

            await MainActor.run {
                switch result {
                case .success(_):
                    self.currentError = nil
                    self.updateResults()

                case .failure(let error):
                    self.currentError = error
                }
            }
        }
    }

    /// Prepare overlay state before showing
    private func prepareOverlayShow(targetApp: NSRunningApplication?) {
        isVisible = true
        KeyboardEventManager.shared.setOverlayVisible(true)

        // Store the target app for future rescans
        currentTargetApp = targetApp

        // Clear previous data - order matters to prevent flash of old results
        // Invalidate all caches to prevent stale elements from previous window/tab
        searchService.invalidateCache()
        searchQuery = ""
        results = []
        // Keep isLoading = false so SearchView is immediately interactive
    }

    /// Show and activate the overlay window
    private func showAndActivateWindow() {
        windowManager.centerWindow(targetApp: currentTargetApp)

        windowManager.showAndActivate()

        // Install click outside monitor to close overlay
        windowManager.installClickOutsideMonitor { [weak self] in
            self?.hide()
        }
    }

    /// Perform async extraction and UI update
    private func performAsyncExtraction(targetApp: NSRunningApplication?) {
        // Defer extraction to next run loop cycle to let window render first
        // Ensures SearchView is interactive before background work starts
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            // Extract in background after window is rendered
            Task.detached(priority: .userInitiated) { [weak self] in
                guard let self = self else { return }
                let result = await self.searchService.extractAndFilter(targetApp: targetApp, filterMode: self.filterMode)

                await MainActor.run {
                    switch result {
                    case .success(let filtered):
                        self.currentError = nil

                        self.updateResults()

                        // Update click handler with all elements for overlap detection
                        self.clickHandler?.setAllElements(filtered.elements)

                        // Log overlay shown event with target app and element count
                        let targetBundleID = self.currentTargetApp?.bundleIdentifier ?? "unknown"
                        EventLogger.shared.log(.overlayShown(targetApp: targetBundleID, elementsCount: filtered.elements.count))

                    case .failure(let error):
                        self.currentError = error
                    }
                }

            }
        }
    }

    /// Hide overlay and set keyboard focus on selected element
    func hideAndFocusSelected() {
        #if DEBUG
        debugLog("hideAndFocusSelected() called")
        #endif

        // Check if we have a valid selected element
        guard !results.isEmpty, selectedIndex >= 0, selectedIndex < results.count else {
            #if DEBUG
            debugLog("   No valid selected element, just hiding")
            #endif
            hide()
            return
        }

        #if DEBUG
        let selectedElement = results[selectedIndex].element
        debugLog("   Selected element: '\(selectedElement.title)' (index: \(selectedIndex))")
        #endif

        // Try to set focus on the selected element before hiding
        clickHandler?.setFocusOnElement(results[selectedIndex].element, targetApp: currentTargetApp)

        // Then hide the overlay
        hide()
    }

    func hide() {
        // Log overlay hidden event (reason needs to be determined by caller context)
        EventLogger.shared.log(.overlayHidden(reason: "manual"))

        isVisible = false
        KeyboardEventManager.shared.setOverlayVisible(false)

        windowManager.hide()
        highlightCoordinator.hide()

        // Restore focus to the target app
        if let targetApp = currentTargetApp {
            targetApp.activate(options: .activateIgnoringOtherApps)
        }

        // Clear all data to prevent publisher from recreating highlights
        searchService.allElements = []
        results = []
        searchQuery = ""

        // Reset filter mode when closing
        filterMode = .all

        // DON'T clear currentTargetApp - preserve it for next hotkey press
    }

    func toggleInputFilterMode() {
        // If already in input mode, do nothing
        if filterMode == .input {
            return
        }

        filterMode = .input

        // Dispatch Hide to state machine
        highlightCoordinator.hide()

        // Clear allElements before cache switch
        searchService.allElements = []

        // Try instant cache switch
        if searchService.switchToFilterMode(.input) {
            // Cache hit - dispatch Show with new filtered elements
            updateResults()
        } else {
            // Cache miss - extraction needed
            rescan()
        }
    }

    func updateResults() {
        #if DEBUG
        debugLog("updateResults() CALLED - STACK TRACE:")
        Thread.callStackSymbols.prefix(5).forEach { debugLog("    \($0)") }
        #endif

        // Guard: Only update if overlay is visible
        guard isVisible else {
            #if DEBUG
            debugLog("    -> isVisible=false, returning")
            #endif
            return
        }

        #if DEBUG
        debugLog("    -> Searching with query='\(searchQuery)', limit=50")
        #endif

        // For contextual search (queries with space), use the saved contextParentIndex
        let isContextualSearch = searchQuery.contains(" ")
        let focusedIndexForSearch = isContextualSearch ? contextParentIndex : 0

        // Perform the search
        results = searchService.search(query: searchQuery, limit: 50, focusedIndex: focusedIndexForSearch)

        let initialSelectedIndex = computeInitialSelection()

        #if DEBUG
        debugLog("    -> initialSelectedIndex=\(initialSelectedIndex), results.count=\(results.count)")
        #endif

        // Update contextParentIndex AFTER search for normal queries
        // This ensures we use the NEW results to find the selected element
        if !isContextualSearch && !results.isEmpty && initialSelectedIndex < results.count {
            let focusedElement = results[initialSelectedIndex].element
            // Find this element in allElements by comparing frame and title
            contextParentIndex = searchService.allElements.firstIndex(where: {
                $0.title == focusedElement.title && $0.frame == focusedElement.frame
            }) ?? 0
            #if DEBUG
            debugLog("    -> Updated context parent: '\(focusedElement.title)' at index \(contextParentIndex)")
            #endif
        }
        #if DEBUG
        if isContextualSearch {
            debugLog("    -> Using context parent at index \(contextParentIndex)")
        }
        #endif

        EventLogger.shared.log(.searchQueryChanged(query: searchQuery, resultsCount: results.count))

        #if DEBUG
        debugLog("    -> Calling highlightCoordinator.update()")
        #endif
        highlightCoordinator.update(
            results: results,
            selectedIndex: initialSelectedIndex,
            shortcutStartIndex: shortcutStartIndex,
            targetScreen: NSScreen.main
        )

        selectedIndex = initialSelectedIndex

        // Update highlight selection to show green highlight
        if !results.isEmpty && initialSelectedIndex < results.count {
            #if DEBUG
            debugLog("    -> Calling updateSelection(\(initialSelectedIndex)) to show green highlight")
            #endif
            updateSelection(to: initialSelectedIndex)
        }
    }

    private func computeInitialSelection() -> Int {
        guard !results.isEmpty else { return 0 }

        // Select first non-static-text element (first with visible label)
        for (index, result) in results.enumerated() {
            if !result.element.isStaticText {
                return index
            }
        }
        return 0
    }

    private func updateSelection(to newIndex: Int) {
        #if DEBUG
        debugLog("updateSelection(to: \(newIndex)) CALLED - current selectedIndex=\(selectedIndex)")
        #endif

        // Guard: Only update if overlay is visible
        guard isVisible else {
            #if DEBUG
            debugLog("    overlay not visible, returning")
            #endif
            return
        }
        guard !results.isEmpty, newIndex < results.count else {
            #if DEBUG
            debugLog("    results empty or index out of bounds")
            #endif
            return
        }

        #if DEBUG
        let selectedElement = results[newIndex].element
        debugLog("    Selected element: '\(selectedElement.title)' role=\(selectedElement.role) frame=\(selectedElement.frame)")
        #endif

        highlightCoordinator.moveCursorToElement(results[newIndex].element)
        highlightCoordinator.updateSelection(selectedIndex: newIndex)

        selectedIndex = newIndex

        // Update contextParentIndex so contextual search (space) uses the newly selected element
        let focusedElement = results[newIndex].element
        contextParentIndex = searchService.allElements.firstIndex(where: {
            $0.title == focusedElement.title && $0.frame == focusedElement.frame
        }) ?? 0

        #if DEBUG
        debugLog("    Updated contextParentIndex to \(contextParentIndex) for '\(focusedElement.title.prefix(30))'")
        #endif
    }

    func selectElement(_ result: SearchResult, keepOpen: Bool) {
        // Call callback - overlay visibility managed by clickElement
        onElementSelected?(result.element, .normal, keepOpen)
    }

    func selectElementWithModifiers(_ result: SearchResult, modifiers: NSEvent.ModifierFlags) {

        let clickType: ClickType
        if modifiers.contains(.command) {
            clickType = .cmdClick
        } else if modifiers.contains(.option) {
            clickType = .rightClick
        } else {
            clickType = .normal
        }

        onElementSelected?(result.element, clickType, false)
    }

    func rescan() {
        guard isVisible else {
            return
        }

        // Log rescan request
        EventLogger.shared.log(.rescanRequested(preservedQuery: searchQuery))

        // Set loading state but DON'T clear search or results yet
        isLoading = true

        // Use stored target app
        let targetForRescan = currentTargetApp

        if targetForRescan == nil {
            isLoading = false
            return
        }

        // Extract and filter elements using coordinator
        Task {
            let result = await searchService.extractAndFilter(targetApp: targetForRescan, filterMode: filterMode)

            await MainActor.run {
                isLoading = false

                switch result {
                case .success(_):
                    self.currentError = nil
                    self.updateResults()

                case .failure(let error):
                    self.currentError = error
                }
            }
        }
    }

    /// Spatial navigation using 2D position (Rust implementation)
    func moveSelectionSpatial(direction: NavigationDirection) {
        #if DEBUG
        debugLog("moveSelectionSpatial called: direction=\(direction), results.count=\(results.count), selectedIndex=\(selectedIndex)")
        #endif
        guard !results.isEmpty else {
            return
        }

        // Extract frames from elements, using labelFrame if available (for label-based navigation)
        var rectsX = RustVec<Double>()
        var rectsY = RustVec<Double>()
        var rectsWidth = RustVec<Double>()
        var rectsHeight = RustVec<Double>()

        for result in results {
            // Use labelFrame if it exists, otherwise fallback to element frame
            let navigationFrame = result.element.labelFrame ?? result.element.frame

            rectsX.push(value: navigationFrame.origin.x)
            rectsY.push(value: navigationFrame.origin.y)
            rectsWidth.push(value: navigationFrame.size.width)
            rectsHeight.push(value: navigationFrame.size.height)
        }

        #if DEBUG
        debugLog("moveSelectionSpatial: Using frames for navigation:")
        for (index, result) in results.enumerated() {
            let frame = result.element.labelFrame ?? result.element.frame
            let usingLabel = result.element.labelFrame != nil
            debugLog("   [\(index)] \(result.element.title): \(usingLabel ? "LABEL" : "ICON") frame=\(frame)")
        }
        #endif

        // Convert direction to u8 (0=Up, 1=Down, 2=Left, 3=Right)
        let directionValue: UInt8 = switch direction {
        case .up: 0
        case .down: 1
        case .left: 2
        case .right: 3
        }

        // Convert current index to i32 (-1 if none selected)
        let currentIdx = Int32(selectedIndex)

        // Call Rust spatial navigation
        let nextIndex = spatial_navigation_bridge(
            rectsX,
            rectsY,
            rectsWidth,
            rectsHeight,
            currentIdx,
            directionValue
        )

        if nextIndex >= 0 {
            #if DEBUG
            debugLog("moveSelectionSpatial: Rust returned nextIndex=\(nextIndex), calling updateSelection")
            #endif
            updateSelection(to: Int(nextIndex))
        }
    }

    /// Select element directly by number (CMD+1 to CMD+5)
    /// Must match label assignment in HighlightCoordinator.createHighlights
    func selectElementByNumber(_ number: Int) {
        var shortcutCount = 0
        for index in shortcutStartIndex..<results.count {
            let result = results[index]
            if !result.element.isStaticText {
                shortcutCount += 1
                if shortcutCount == number {
                    selectElement(result, keepOpen: false)
                    return
                }
            }
        }
    }

}

struct MainContentView: View {
    @Bindable var controller: SearchInputWindowController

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
                // Always show SearchView (even during loading) so input is immediately available
                SearchView(
                    searchQuery: $controller.searchQuery,
                    results: $controller.results,
                    selectedIndex: $controller.selectedIndex,
                    filterMode: $controller.filterMode,
                    onSelect: { result in
                        controller.selectElement(result, keepOpen: false)
                    },
                    onSelectWithModifiers: { result, modifiers in
                        controller.selectElementWithModifiers(result, modifiers: modifiers)
                    },
                    onCancel: {
                        controller.hide()
                    },
                    onNumberKey: { number in
                        controller.selectElementByNumber(number)
                    },
                    onPassthroughShortcut: {
                        controller.hide()
                    },
                    onPreferencesRequested: {
                        controller.onPreferencesRequested?()
                    },
                    onBackspaceOnEmpty: {
                        // Exit input mode when backspace on empty text
                        if controller.filterMode == .input {
                            controller.filterMode = .all
                            controller.rescan()
                        }
                    },
                    onSearchTextChange: {
                        controller.updateResults()
                    }
                )
            }
        }
    }
}
