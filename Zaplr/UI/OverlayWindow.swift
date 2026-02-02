import SwiftUI
import AppKit

// MARK: - Coordinate Conversion Utility

/// Utility for converting between different coordinate systems in macOS
///
/// Coordinate Systems:
/// - AXUIElement: Y=0 at TOP of screen (standard macOS)
/// - NSScreen:    Y=0 at BOTTOM of screen (OpenGL/Metal style)
///
/// TODO: Move to separate file Zaplr/Utils/CoordinateConverter.swift when Xcode project setup allows
struct CoordinateConverter {

    /// Convert from AXUIElement coordinates to NSScreen coordinates
    static func axToScreen(axPosition: CGPoint, size: CGSize, screenHeight: CGFloat) -> CGPoint {
        // Formula: NSScreen_Y = screen_height - AX_Y - window_height
        let screenY = screenHeight - axPosition.y - size.height
        return CGPoint(x: axPosition.x, y: screenY)
    }

    /// Convert from NSScreen coordinates to AXUIElement coordinates
    static func screenToAX(screenPosition: CGPoint, size: CGSize, screenHeight: CGFloat) -> CGPoint {
        // Inverse formula: AX_Y = screen_height - NSScreen_Y - window_height
        let axY = screenHeight - screenPosition.y - size.height
        return CGPoint(x: screenPosition.x, y: axY)
    }

    /// Get the screen height for a given screen, with safe fallbacks
    static func getScreenHeight(for screen: NSScreen? = nil) -> CGFloat {
        return screen?.frame.height ?? NSScreen.main?.frame.height ?? NSScreen.screens.first?.frame.height ?? 0
    }
}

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

@MainActor
class SearchInputWindowController: NSObject, ObservableObject {
    private var window: SearchInputWindow?
    private var hostingView: NSHostingView<MainContentView>?
    private var clickOutsideMonitor: Any?

    // SwiftUI bindings - @Published required for $property syntax in MainContentView
    @Published var searchQuery: String = ""       // Bound to SearchView text field
    @Published var results: [SearchResult] = []   // Bound to SearchView results list

    // WARNING: State duplication - selectedIndex also exists in:
    // - HighlightRenderer.currentSelectedIndex (for rendering)
    // - Rust StateMachine (future single source of truth)
    // TODO: Consolidate to Rust StateMachine as single source of truth
    @Published var selectedIndex: Int = 0         // Bound to SearchView selection state

    @Published var filterMode: FilterMode = .all  // Bound to SearchView filter mode indicator

    // For contextual search: remember the parent element index when user types space
    private var contextParentIndex: Int = 0

    // State management - @Published for SwiftUI view updates
    @Published var currentError: AccessibilityError?  // Triggers ErrorView display
    @Published var isVisible: Bool = false            // Controls window visibility
    @Published var isLoading: Bool = false            // Shows loading indicator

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

        // REMOVED: Automatic publishers that caused race conditions
        // updateResults() and updateSelection() are now called MANUALLY
        // only when needed, with proper isVisible guards
    }

    deinit {
        // Ensure click monitor is removed to prevent resource leak
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
            debugLog("🧹 SearchInputWindowController deinit - click monitor cleaned up")
        }
    }

    func prewarmWindow() {
        // Create window if not exists
        if window == nil {
            createWindow()
        }

        // Pre-allocate highlight renderer
    }

    func show(targetApp: NSRunningApplication? = nil) {
        // Set accessibility value to indicate window is shown
        window?.setAccessibilityValue("true")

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

    private func centerWindow() {
        guard let window = window else { return }

        // Fixed overlay size - centered on target window or screen
        let overlayWidth: CGFloat = Constants.overlayWidth
        let overlayHeight: CGFloat = Constants.overlayHeight

        // Try to get the focused window frame from the target app
        var targetFrame: CGRect? = nil
        if let targetApp = currentTargetApp, let pid = targetApp.processIdentifier as pid_t? {
            let app = AXUIElementCreateApplication(pid)
            var focusedWindow: CFTypeRef?
            let result = AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focusedWindow)

            if result == .success,
               let window = focusedWindow,
               let windowElement = AXSafeCast.toAXElement(window) {
                var positionValue: CFTypeRef?
                var sizeValue: CFTypeRef?

                if AXUIElementCopyAttributeValue(windowElement, kAXPositionAttribute as CFString, &positionValue) == .success,
                   AXUIElementCopyAttributeValue(windowElement, kAXSizeAttribute as CFString, &sizeValue) == .success,
                   let position = AXSafeCast.toCGPoint(positionValue),
                   let size = AXSafeCast.toCGSize(sizeValue) {
                    // Convert from AX coordinates to NSScreen coordinates
                    let screenHeight = CoordinateConverter.getScreenHeight()
                    guard screenHeight > 0 else {
                        print("⚠️  No screen available for coordinate conversion")
                        return
                    }

                    let screenPosition = CoordinateConverter.axToScreen(
                        axPosition: position,
                        size: size,
                        screenHeight: screenHeight
                    )

                    targetFrame = CGRect(origin: screenPosition, size: size)
                }
            }
        }

        // Find the screen that contains the target window (important for multi-screen/mirroring)
        var targetScreen: NSScreen?
        if let targetFrame = targetFrame {
            // Find screen with largest intersection area with target window
            var maxIntersection: CGFloat = 0
            for screen in NSScreen.screens {
                let intersection = screen.frame.intersection(targetFrame)
                let area = intersection.width * intersection.height

                if area > maxIntersection {
                    maxIntersection = area
                    targetScreen = screen
                }
            }
        }

        // Fallback to main screen if target screen not found
        guard let screen = targetScreen ?? NSScreen.main ?? NSScreen.screens.first else {
            print("⚠️  OverlayWindow: No screen available - cannot center window")
            return
        }

        // Calculate center position
        let referenceFrame = targetFrame ?? screen.visibleFrame
        let x = referenceFrame.midX - overlayWidth / 2
        let y = referenceFrame.midY - overlayHeight / 2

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
                self.hide()
            }
        }
    }

    private func createWindow() {
        window = SearchInputWindow()

        let mainView = MainContentView(controller: self)

        hostingView = NSHostingView(rootView: mainView)
        window?.contentView = hostingView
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
                    // searchService already updated allElements and shortcutStartIndex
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
        // Window already created by prewarmWindow() - just center and show it
        centerWindow()

        // Activate app BEFORE showing window for reliable keyboard focus
        NSApp.activate()

        // Show window and make it key
        window?.makeKeyAndOrderFront(nil)

        // Install click outside monitor to close overlay
        installClickOutsideMonitor()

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
                    // No need to set isLoading = false since we never set it to true

                    switch result {
                    case .success(let filtered):
                        self.currentError = nil
                        // searchService already updated allElements and shortcutStartIndex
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
        debugLog("🎯 hideAndFocusSelected() called")

        // Check if we have a valid selected element
        guard !results.isEmpty, selectedIndex >= 0, selectedIndex < results.count else {
            debugLog("   ⚠️ No valid selected element, just hiding")
            hide()
            return
        }

        let selectedElement = results[selectedIndex].element
        debugLog("   Selected element: '\(selectedElement.title)' (index: \(selectedIndex))")

        // Try to set focus on the selected element before hiding
        clickHandler?.setFocusOnElement(selectedElement, targetApp: currentTargetApp)

        // Then hide the overlay
        hide()
    }

    func hide() {

        // Set accessibility value to indicate window is hidden
        window?.setAccessibilityValue("false")

        // Log overlay hidden event (reason needs to be determined by caller context)
        EventLogger.shared.log(.overlayHidden(reason: "manual"))

        isVisible = false
        KeyboardEventManager.shared.setOverlayVisible(false)

        window?.orderOut(nil)

        highlightCoordinator.hide()

        // Remove click monitor
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }

        // Restore focus to the target app
        if let targetApp = currentTargetApp {
            targetApp.activate(options: .activateIgnoringOtherApps)
        }

        // Clear all data to prevent publisher from recreating highlights
        searchService.allElements = []
        results = []
        searchQuery = ""  // This will trigger publisher after 10ms with empty allElements

        // Reset filter mode when closing
        filterMode = .all

        // DON'T clear currentTargetApp - preserve it for next hotkey press
    }

    func toggleInputFilterMode() {
        // If already in input mode, do nothing
        if filterMode == .input {
            return
        }

        let oldMode = filterMode
        filterMode = .input

        // Dispatch Hide to state machine
        highlightCoordinator.hide()

        // Clear allElements before cache switch
        searchService.allElements = []

        // Try instant cache switch
        if searchService.switchToFilterMode(.input) {
            // Cache hit - dispatch Show with new filtered elements
            updateResults()  // Will dispatch Show to state machine
        } else {
            // Cache miss - extraction needed
            rescan()
        }
    }

    func updateResults() {
        debugLog("🔥🔥🔥 updateResults() CALLED - STACK TRACE:")
        Thread.callStackSymbols.prefix(5).forEach { debugLog("    \($0)") }

        // Guard: Only update if overlay is visible
        guard isVisible else {
            debugLog("    → isVisible=false, returning")
            return
        }

        debugLog("    → Searching with query='\(searchQuery)', limit=50")

        // For contextual search (queries with space), use the saved contextParentIndex
        let isContextualSearch = searchQuery.contains(" ")
        let focusedIndexForSearch = isContextualSearch ? contextParentIndex : 0

        // Perform the search
        results = searchService.search(query: searchQuery, limit: 50, focusedIndex: focusedIndexForSearch)

        let initialSelectedIndex = computeInitialSelection()
        debugLog("    → initialSelectedIndex=\(initialSelectedIndex), results.count=\(results.count)")

        // Update contextParentIndex AFTER search for normal queries
        // This ensures we use the NEW results to find the selected element
        if !isContextualSearch && !results.isEmpty && initialSelectedIndex < results.count {
            let focusedElement = results[initialSelectedIndex].element
            // Find this element in allElements by comparing frame and title
            contextParentIndex = searchService.allElements.firstIndex(where: {
                $0.title == focusedElement.title && $0.frame == focusedElement.frame
            }) ?? 0
            debugLog("    → Updated context parent: '\(focusedElement.title)' at index \(contextParentIndex)")
        } else if isContextualSearch {
            debugLog("    → Using context parent at index \(contextParentIndex)")
        }

        EventLogger.shared.log(.searchQueryChanged(query: searchQuery, resultsCount: results.count))

        debugLog("    → Calling highlightCoordinator.update()")
        highlightCoordinator.update(
            results: results,
            selectedIndex: initialSelectedIndex,
            shortcutStartIndex: shortcutStartIndex,
            targetScreen: NSScreen.main
        )

        debugLog("    → Setting selectedIndex=\(initialSelectedIndex)")
        selectedIndex = initialSelectedIndex

        // Update highlight selection to show green highlight
        if !results.isEmpty && initialSelectedIndex < results.count {
            debugLog("    → Calling updateSelection(\(initialSelectedIndex)) to show green highlight")
            updateSelection(to: initialSelectedIndex)
        }

        debugLog("    → updateResults() COMPLETED")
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
        debugLog("🎯🎯🎯 updateSelection(to: \(newIndex)) CALLED - current selectedIndex=\(selectedIndex)")

        // Guard: Only update if overlay is visible
        guard isVisible else {
            debugLog("    ⚠️ overlay not visible, returning")
            return
        }
        guard !results.isEmpty, newIndex < results.count else {
            debugLog("    ⚠️ results empty or index out of bounds")
            return
        }

        // DEBUG: Log selected element title and details
        let selectedElement = results[newIndex].element
        debugLog("    📍 Selected element details:")
        debugLog("       - Title: '\(selectedElement.title)'")
        debugLog("       - Role: \(selectedElement.role)")
        debugLog("       - Frame: \(selectedElement.frame)")
        debugLog("       - IsStaticText: \(selectedElement.isStaticText)")

        debugLog("    → Moving cursor to element at index \(newIndex)")
        highlightCoordinator.moveCursorToElement(results[newIndex].element)

        debugLog("    → Calling highlightCoordinator.updateSelection(\(newIndex))")
        highlightCoordinator.updateSelection(selectedIndex: newIndex)

        debugLog("    → Setting @Published selectedIndex property from \(selectedIndex) to \(newIndex)")
        debugLog("    → ⚠️ THIS MAY TRIGGER @Published OBSERVERS!")
        selectedIndex = newIndex
        debugLog("    → selectedIndex now = \(selectedIndex)")

        // Update contextParentIndex so contextual search (space) uses the newly selected element
        let focusedElement = results[newIndex].element
        contextParentIndex = searchService.allElements.firstIndex(where: {
            $0.title == focusedElement.title && $0.frame == focusedElement.frame
        }) ?? 0
        debugLog("    → Updated contextParentIndex to \(contextParentIndex) for '\(focusedElement.title.prefix(30))'")

        debugLog("    ✅ updateSelection completed")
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

        // Note: Cache is NOT invalidated here - extraction will update appropriate cache
        // Cache invalidation only happens on app change or manual rescan (Cmd+Opt+Ctrl+Shift+R)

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
                    // searchService already updated allElements and shortcutStartIndex

                    // Update results with new filtered elements
                    // Don't restore searchQuery - it should remain unchanged during rescan
                    self.updateResults()

                case .failure(let error):
                    self.currentError = error
                }
            }
        }
    }

    /// Spatial navigation using 2D position (Rust implementation)
    func moveSelectionSpatial(direction: NavigationDirection) {
        debugLog("🎯 moveSelectionSpatial called: direction=\(direction), results.count=\(results.count), selectedIndex=\(selectedIndex)")
        guard !results.isEmpty else {
            debugLog("⚠️ moveSelectionSpatial: results is empty, returning")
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

        debugLog("🎯 moveSelectionSpatial: Using frames for navigation:")
        for (index, result) in results.enumerated() {
            let frame = result.element.labelFrame ?? result.element.frame
            let usingLabel = result.element.labelFrame != nil
            debugLog("   [\(index)] \(result.element.title): \(usingLabel ? "LABEL" : "ICON") frame=\(frame)")
        }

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
            debugLog("🎯 moveSelectionSpatial: Rust returned nextIndex=\(nextIndex), calling updateSelection")
            updateSelection(to: Int(nextIndex))
        } else {
            debugLog("⚠️ moveSelectionSpatial: Rust returned no valid candidate")
        }
    }

    /// Select element directly by number (CMD+1 to CMD+5)
    /// Maps cmd+N to the Nth element that has a visible label (skips static text)
    func selectElementByNumber(_ number: Int) {
        var labelCount = 0
        for result in results {
            if !result.element.isStaticText {
                labelCount += 1
                if labelCount == number {
                    selectElement(result, keepOpen: false)
                    return
                }
            }
        }
    }

}

struct MainContentView: View {
    @ObservedObject var controller: SearchInputWindowController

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
