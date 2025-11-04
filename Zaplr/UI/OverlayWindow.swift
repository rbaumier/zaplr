import SwiftUI
import AppKit
import Combine

// MARK: - Element Cache Repository

/// Repository for element-related caching with TTL support
class ElementCacheRepository {
    // Cache entries with timestamps for TTL
    private struct CacheEntry<T> {
        let value: T
        let timestamp: Date
    }

    private var visibleTextCache: [String: CacheEntry<Bool>] = [:]
    private var parentRoleCache: [Int: CacheEntry<String?>] = [:]
    private var lastBundleID: String?

    // Cache TTL (time-to-live) in seconds
    private let cacheTTL: TimeInterval = 300 // 5 minutes

    // MARK: - Visible Text Cache

    func getVisibleText(key: String) -> Bool? {
        guard let entry = visibleTextCache[key] else { return nil }

        // Check if entry expired
        if Date().timeIntervalSince(entry.timestamp) > cacheTTL {
            visibleTextCache.removeValue(forKey: key)
            return nil
        }

        return entry.value
    }

    func setVisibleText(key: String, value: Bool) {
        visibleTextCache[key] = CacheEntry(value: value, timestamp: Date())
    }

    // MARK: - Parent Role Cache

    func getParentRole(key: Int) -> String?? {
        guard let entry = parentRoleCache[key] else { return nil }

        // Check if entry expired
        if Date().timeIntervalSince(entry.timestamp) > cacheTTL {
            parentRoleCache.removeValue(forKey: key)
            return nil
        }

        return entry.value
    }

    func setParentRole(key: Int, value: String?) {
        parentRoleCache[key] = CacheEntry(value: value, timestamp: Date())
    }

    // MARK: - Cache Management

    func shouldClearCache(for bundleID: String?) -> Bool {
        return bundleID != lastBundleID
    }

    func clearIfNeeded(for bundleID: String?) -> Bool {
        if shouldClearCache(for: bundleID) {
            clear()
            lastBundleID = bundleID
            return true
        }
        return false
    }

    func clear() {
        visibleTextCache.removeAll()
        parentRoleCache.removeAll()
    }

    func size() -> (visibleText: Int, parentRole: Int) {
        return (visibleTextCache.count, parentRoleCache.count)
    }
}

// MARK: - Overlay Window

class OverlayWindow: NSPanel {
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

        // Center on screen
        self.center()
        debugLog("🪟 Overlay window level: \(self.level.rawValue)")
    }

    // Override to allow the panel to become key window and receive keyboard input
    override var canBecomeKey: Bool {
        return true
    }

    override var canBecomeMain: Bool {
        return true  // CHANGED to true to allow app activation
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
    @Published var isLoading: Bool = false

    private let extractor = AccessibilityExtractor()
    private let matcher = FuzzyMatcher()
    private var allElements: [UIElement] = []
    private lazy var highlightRenderer: HighlightRenderer = {
        return HighlightRenderer()
    }()
    private var cancellables = Set<AnyCancellable>()
    // Changed from private to internal so ZaplrApp can access it for logging and preservation
    internal var currentTargetApp: NSRunningApplication?
    // Element cache repository with TTL support
    private let cacheRepository = ElementCacheRepository()

    // Context-aware filtering
    private let filterEngine = ElementFilterEngine()
    internal var shortcutStartIndex: Int = 0  // Internal for ZaplrApp access

    var onElementSelected: ((UIElement, ClickType, Bool) -> Void)?
    var onPreferencesRequested: (() -> Void)?

    override init() {
        super.init()

        // React to search query changes
        $searchQuery
            .debounce(for: .milliseconds(10), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateResults()
            }
            .store(in: &cancellables)

        // React to selected index changes - only update selection style, not full re-render
        $selectedIndex
            .sink { [weak self] newIndex in
                self?.updateSelection(to: newIndex)
            }
            .store(in: &cancellables)
    }

    func prewarmWindow() {
        // Create window if not exists
        if window == nil {
            createWindow()
            debugLog("🪟 Overlay window created (hidden)")
        }

        // Pre-allocate highlight renderer (lazy var - just access it)
        _ = highlightRenderer
        debugLog("🎨 Highlight renderer pre-allocated")
    }

    func show(targetApp: NSRunningApplication? = nil) {
        // In test mode, just log the action and set visibility state
        if TestingEnvironment.shared.isTestMode {
            ActionLogger.shared.log("overlay_show", context: ["targetApp": targetApp?.bundleIdentifier ?? "nil"])
            isVisible = true
            KeyboardEventManager.shared.setOverlayVisible(true)
            return
        }

        PerformanceProfiler.shared.start("4_overlay_show_total")

        debugLog("📂 OverlayWindow.show() called")
        debugLog("   targetApp param: \(targetApp?.bundleIdentifier ?? "nil")")
        debugLog("   currentTargetApp: \(currentTargetApp?.bundleIdentifier ?? "nil")")
        debugLog("   isVisible: \(isVisible)")

        PerformanceProfiler.shared.start("4a_cache_check")
        // Determine target app for this show() call
        let targetForExtraction = targetApp ?? NSWorkspace.shared.frontmostApplication
        let newBundleID = targetForExtraction?.bundleIdentifier

        // Clear cache if target app changed (using repository)
        if cacheRepository.clearIfNeeded(for: newBundleID) {
            debugLog("🗑️ Cache cleared: app changed to \(newBundleID ?? "nil")")
        } else {
            let size = cacheRepository.size()
            debugLog("♻️ Cache preserved: same app (\(newBundleID ?? "nil")), size: \(size.visibleText) visible, \(size.parentRole) parent")
        }
        PerformanceProfiler.shared.end("4a_cache_check")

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
        let overlayWidth: CGFloat = 200
        let overlayHeight: CGFloat = 500

        // Try to get the focused window frame from the target app
        var targetFrame: CGRect? = nil
        if let targetApp = currentTargetApp, let pid = targetApp.processIdentifier as pid_t? {
            let app = AXUIElementCreateApplication(pid)
            var focusedWindow: CFTypeRef?
            let result = AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focusedWindow)

            if result == .success, let window = focusedWindow {
                var positionValue: CFTypeRef?
                var sizeValue: CFTypeRef?

                if AXUIElementCopyAttributeValue(window as! AXUIElement, kAXPositionAttribute as CFString, &positionValue) == .success,
                   AXUIElementCopyAttributeValue(window as! AXUIElement, kAXSizeAttribute as CFString, &sizeValue) == .success {

                    var position = CGPoint.zero
                    var size = CGSize.zero

                    if AXValueGetValue(positionValue as! AXValue, .cgPoint, &position),
                       AXValueGetValue(sizeValue as! AXValue, .cgSize, &size) {
                        // CRITICAL: AXUIElement uses Y=0 at TOP, NSScreen uses Y=0 at BOTTOM
                        // Must convert coordinates from AX system to NSScreen system
                        // Formula: NSScreen_Y = screen_height - AX_Y - window_height

                        // Get primary screen height for conversion
                        let screenHeight = NSScreen.main?.frame.height ?? NSScreen.screens.first!.frame.height
                        let convertedY = screenHeight - position.y - size.height

                        debugLog("🔄 Coordinate conversion: AX Y=\(position.y) → NSScreen Y=\(convertedY) (screen height=\(screenHeight))")

                        targetFrame = CGRect(x: position.x, y: convertedY, width: size.width, height: size.height)
                        debugLog("🎯 Target window frame (converted): \(targetFrame!)")
                    }
                }
            }
        }

        // Find the screen that contains the target window (important for multi-screen/mirroring)
        var targetScreen: NSScreen?
        if let targetFrame = targetFrame {
            // Log all available screens
            debugLog("🖥️ Available screens:")
            for (index, screen) in NSScreen.screens.enumerated() {
                debugLog("   Screen \(index): frame=\(screen.frame), visibleFrame=\(screen.visibleFrame)")
            }

            // Calculate target window center
            let targetCenter = CGPoint(x: targetFrame.midX, y: targetFrame.midY)
            debugLog("🎯 Target window center: (\(targetCenter.x), \(targetCenter.y))")

            // Find screen with largest intersection area with target window
            var maxIntersection: CGFloat = 0
            for screen in NSScreen.screens {
                let intersection = screen.frame.intersection(targetFrame)
                let area = intersection.width * intersection.height
                debugLog("   Screen \(screen.frame): intersection area = \(area)")

                if area > maxIntersection {
                    maxIntersection = area
                    targetScreen = screen
                }
            }

            if let foundScreen = targetScreen {
                debugLog("🖥️ Found target screen with largest intersection (\(maxIntersection) px²): \(foundScreen.frame)")
            } else {
                debugLog("⚠️ No screen found containing target window, using main screen")
            }
        }

        // Fallback to main screen if target screen not found
        let screen = targetScreen ?? NSScreen.main ?? NSScreen.screens.first!
        debugLog("📺 Using screen: \(screen.frame)")

        // Calculate center position
        let referenceFrame = targetFrame ?? screen.visibleFrame
        let x = referenceFrame.midX - overlayWidth / 2
        let y = referenceFrame.midY - overlayHeight / 2

        debugLog("📍 Centering overlay at (\(x), \(y)) - reference: \(targetFrame != nil ? "target window" : "screen")")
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

    /// Handle rescan when overlay is already visible
    private func handleRescan(targetApp: NSRunningApplication?) {
        debugLog("   → Rescan path (already visible)")
        searchQuery = ""
        results = []

        // Force a fresh extraction (bypass cache)
        extractor.invalidateCache()

        // Use stored target app - DON'T recapture frontmost (that's Zaplr now!)
        let targetForRescan = currentTargetApp ?? targetApp

        if targetForRescan == nil {
            debugLog("⚠️ No target app available for rescan!")
        } else {
            debugLog("🎯 Rescanning app: \(targetForRescan?.bundleIdentifier ?? "unknown")")
        }

        // Extract elements
        Task {
            let result = await extractor.extractElements(targetApp: targetForRescan)

            await MainActor.run {
                switch result {
                case .success(let (elements, context)):
                    self.currentError = nil

                    // Apply context-aware filtering
                    let (filteredElements, startIndex) = self.filterEngine.filter(elements, context: context)
                    self.allElements = filteredElements
                    self.shortcutStartIndex = startIndex

                    debugLog("🔄 Rescanned: \(elements.count) elements -> \(filteredElements.count) after filtering from \(targetForRescan?.bundleIdentifier ?? "unknown")")
                    debugLog("   Shortcut start index: \(startIndex)")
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

        PerformanceProfiler.shared.start("4b_window_show_instant")

        // INSTANT: Clear previous data (keep isLoading = false so SearchView shows immediately)
        searchQuery = ""
        results = []
        // Note: isLoading stays false so SearchView is visible immediately
    }

    /// Show and activate the overlay window
    private func showAndActivateWindow() {
        // Window already created by prewarmWindow() - just center and show it
        centerWindow()

        // Activate app BEFORE showing window for reliable keyboard focus
        NSApp.activate(ignoringOtherApps: true)
        debugLog("🔵 After NSApp.activate:")
        debugLog("   NSApp.isActive: \(NSApp.isActive)")
        debugLog("   NSApp.activationPolicy: \(NSApp.activationPolicy().rawValue)")

        // Show window and make it key
        window?.makeKeyAndOrderFront(nil)

        // Verify window became key and main
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            debugLog("🔵 After makeKeyAndOrderFront (100ms delay):")
            debugLog("   Window.isKeyWindow: \(self?.window?.isKeyWindow ?? false)")
            debugLog("   Window.isMainWindow: \(self?.window?.isMainWindow ?? false)")
            debugLog("   NSApp.isActive: \(NSApp.isActive)")
            debugLog("   NSApp.keyWindow: \(NSApp.keyWindow != nil)")
            debugLog("   NSApp.mainWindow: \(NSApp.mainWindow != nil)")
        }

        // Install click outside monitor to close overlay
        installClickOutsideMonitor()

        PerformanceProfiler.shared.end("4b_window_show_instant")
        debugLog("⚡ Overlay shown instantly (loading state)")
    }

    /// Perform async extraction and UI update
    private func performAsyncExtraction(targetApp: NSRunningApplication?) {
        // CRITICAL: Give the run loop a chance to render the window BEFORE starting extraction
        // This ensures the SearchView is visible and accepting input before the extraction blocks
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            // NOW extract in background - window is already rendered
            Task.detached(priority: .userInitiated) { [weak self] in
                guard let self = self else { return }
                PerformanceProfiler.shared.start("5_extraction_async")
                let result = await self.extractor.extractElements(targetApp: targetApp)
                PerformanceProfiler.shared.end("5_extraction_async")

                PerformanceProfiler.shared.start("6_ui_update")
                await MainActor.run {
                    // No need to set isLoading = false since we never set it to true

                    switch result {
                    case .success(let (elements, context)):
                        self.currentError = nil

                        // Apply context-aware filtering
                        let (filteredElements, startIndex) = self.filterEngine.filter(elements, context: context)
                        self.allElements = filteredElements
                        self.shortcutStartIndex = startIndex

                        print("Extracted \(elements.count) elements -> \(filteredElements.count) after filtering")
                        debugLog("   Context: bundle=\(context.bundleIdentifier ?? "nil"), url=\(context.url ?? "nil")")
                        debugLog("   Shortcut start index: \(startIndex)")
                        self.updateResults()

                        // Log overlay shown event with target app and element count
                        let targetBundleID = self.currentTargetApp?.bundleIdentifier ?? "unknown"
                        EventLogger.shared.log(.overlayShown(targetApp: targetBundleID, elementsCount: filteredElements.count))

                    case .failure(let error):
                        self.currentError = error
                    }
                }
                PerformanceProfiler.shared.end("6_ui_update")

                PerformanceProfiler.shared.end("4_overlay_show_total")
                debugLog(PerformanceProfiler.shared.report())
            }
        }
    }

    func hide() {
        // In test mode, just log the action and set visibility state
        if TestingEnvironment.shared.isTestMode {
            ActionLogger.shared.log("overlay_hide", context: ["targetApp": currentTargetApp?.bundleIdentifier ?? "nil"])
            ActionLogger.shared.log("overlay_hidden")
            isVisible = false
            KeyboardEventManager.shared.setOverlayVisible(false)
            return
        }

        // Log overlay hidden event (reason needs to be determined by caller context)
        EventLogger.shared.log(.overlayHidden(reason: "manual"))

        isVisible = false
        KeyboardEventManager.shared.setOverlayVisible(false)
        window?.orderOut(nil)
        highlightRenderer.hide()

        // Remove click monitor
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }

        // Restore focus to the target app
        if let targetApp = currentTargetApp {
            targetApp.activate(options: .activateIgnoringOtherApps)
            debugLog("   ✅ Focus restored to: \(targetApp.bundleIdentifier ?? "unknown")")
        }

        // Clear search and results
        searchQuery = ""
        results = []
        allElements = []

        // DON'T clear currentTargetApp - preserve it for next hotkey press
    }

    // Helper function to check if an element is an icon (no visible text child)
    private func isIconElement(_ element: UIElement) -> Bool {
        if let axElement = element.axElement {
            // Swift extraction - can check children
            return !hasVisibleTextChildCached(element: axElement, matchingTitle: element.title)
        } else {
            // Rust extraction - assume icon if title is short (heuristic)
            return element.title.count <= 3
        }
    }

    func updateResults() {
        let startTime = CFAbsoluteTimeGetCurrent()

        // Log search query change in test mode
        if TestingEnvironment.shared.isTestMode {
            if !searchQuery.isEmpty {
                ActionLogger.shared.log("search_query_changed", context: ["query": searchQuery])
            }
        }

        // With empty search: show ALL ELEMENTS (so we can see all searchable items)
        if searchQuery.isEmpty {
            debugLog("🔍 updateResults() - Empty query, showing all \(allElements.count) elements")
            results = allElements.map { element in
                SearchResult(element: element, score: 100, matchedIndices: [])
            }
            debugLog("🔍 updateResults() - Found \(results.count) elements")
        } else {
            // Fuzzy matching when there's a search query, limited to 9
            let matchStart = CFAbsoluteTimeGetCurrent()
            let candidates = allElements.map { $0.searchableText }
            let limit = 9
            let matches = matcher.match(query: searchQuery, candidates: candidates, limit: limit)
            let matchTime = (CFAbsoluteTimeGetCurrent() - matchStart) * 1000

            debugLog("🔍 updateResults() - \(matches.count) matches from \(allElements.count) elements (limit: \(limit)) in \(String(format: "%.1f", matchTime))ms")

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
        }

        // When no filter: select top-left element using spatial navigation
        // When filtering: select best match (index 0)
        if !results.isEmpty {
            if searchQuery.isEmpty {
                // No filter: find top-left element (spatial navigation initial selection)
                let elements = results.map { $0.element }
                if let topLeftIndex = findNextElementIndex(from: elements, currentIndex: nil, in: .down) {
                    selectedIndex = topLeftIndex
                    debugLog("🎯 Initial selection: index \(topLeftIndex), title: '\(results[topLeftIndex].element.title)', frame: \(results[topLeftIndex].element.frame)")
                } else {
                    selectedIndex = 0
                }
            } else {
                // With filter: select best match
                selectedIndex = 0
            }
            moveCursorToElement(results[selectedIndex].element)
        } else {
            selectedIndex = 0
        }

        let totalTime = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
        debugLog("⏱️ updateResults() total: \(String(format: "%.1f", totalTime))ms")

        // Log results count in test mode
        if TestingEnvironment.shared.isTestMode {
            ActionLogger.shared.log("results_count", context: ["count": String(results.count)])
        }

        // Log search query change event
        EventLogger.shared.log(.searchQueryChanged(query: searchQuery, resultsCount: results.count))

        // Update highlights
        updateHighlights()
    }

    private func updateSelection(to newIndex: Int) {
        // Optimized: Just move cursor and update visual selection, no full re-render
        guard !results.isEmpty, newIndex < results.count else { return }

        debugLog("⚡ updateSelection() - fast path, no re-render (index: \(newIndex))")

        // Move cursor to the newly selected element
        moveCursorToElement(results[newIndex].element)

        // Update highlight styles without recalculating label positions
        highlightRenderer.updateSelectionStyle(selectedIndex: newIndex)
    }

    private func updateHighlights() {
        let startTime = CFAbsoluteTimeGetCurrent()
        print("🎨 updateHighlights() called - \(results.count) results, selectedIndex: \(selectedIndex)")
        debugLog("🎨 updateHighlights() - \(results.count) results, searchQuery: '\(searchQuery)'")
        var highlights: [HighlightRenderer.Highlight] = []

        var iconCheckTime: Double = 0

        // Don't clear the log - keep appending for debugging
        // logElementPositions(results: [])

        // Show borders for all elements, but only first 5 have keyboard shortcuts
        for (index, result) in results.enumerated() {
            var title = result.element.title
            let isSelected = index == selectedIndex

            // Remove https://www. or https:// prefix
            if title.hasPrefix("https://www.") {
                title = String(title.dropFirst("https://www.".count))
            } else if title.hasPrefix("https://") {
                title = String(title.dropFirst("https://".count))
            }

            // Truncate title to 10 characters max
            let truncatedTitle = title.count > 10 ? String(title.prefix(10)) : title

            // Keyboard shortcuts (⌘1 to ⌘5) start from shortcutStartIndex
            // This ensures shortcuts align with main content in browsers
            let label: String
            if index >= shortcutStartIndex && index < shortcutStartIndex + 5 {
                let shortcutNumber = index - shortcutStartIndex + 1
                let shortcut = "⌘\(shortcutNumber)"
                label = "\(truncatedTitle) \(shortcut)"
            } else {
                // No shortcut for elements before shortcutStartIndex or beyond first 5
                label = truncatedTitle
            }

            // Use centralized style logic from HighlightRenderer
            let style = HighlightRenderer.styleForSelection(isSelected: isSelected)
            let (red, green, blue, lineWidth, fillAlpha) = (style.red, style.green, style.blue, style.lineWidth, style.fillAlpha)

            if isSelected {
                debugLog("  ✅ Selected element \(index): '\(title)' at \(result.element.frame)")
            }

            highlights.append(HighlightRenderer.Highlight(
                frame: result.element.frame,
                red: red,
                green: green,
                blue: blue,
                alpha: 0.9,
                lineWidth: lineWidth,
                connectionStart: .zero,
                connectionEnd: .zero,
                label: label,
                fillAlpha: fillAlpha
            ))
        }

        debugLog("  Total highlights: \(highlights.count)")
        print("  Total highlights: \(highlights.count)")

        // Log element positions to file
        let debugPath = "/tmp/zaplr-debug.log"
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        if let debugHandle = FileHandle(forWritingAtPath: debugPath) {
            debugHandle.seekToEndOfFile()
            debugHandle.write("[\(timestamp)] About to log \(results.count) results from updateHighlights\n".data(using: .utf8)!)
            debugHandle.closeFile()
        } else {
            try? "[\(timestamp)] About to log \(results.count) results from updateHighlights\n".write(toFile: debugPath, atomically: true, encoding: .utf8)
        }
        logElementPositions(results: results)

        // Detect the screen that contains the elements
        let targetScreen: NSScreen? = {
            guard let firstResult = results.first else { return nil }
            let frame = firstResult.element.frame

            // Find screen that contains this point
            return NSScreen.screens.first { screen in
                screen.frame.contains(frame.origin)
            }
        }()

        let renderStart = CFAbsoluteTimeGetCurrent()
        if highlights.isEmpty {
            print("  -> Hiding highlights (empty)")
            highlightRenderer.hide()
        } else {
            print("  -> Showing \(highlights.count) highlights")
            highlightRenderer.show(highlights: highlights, targetScreen: targetScreen)
        }
        let renderTime = (CFAbsoluteTimeGetCurrent() - renderStart) * 1000

        let totalTime = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
        debugLog("⏱️ updateHighlights() - iconCheck: \(String(format: "%.1f", iconCheckTime))ms, render: \(String(format: "%.1f", renderTime))ms, total: \(String(format: "%.1f", totalTime))ms")
    }

    func selectElement(_ result: SearchResult, keepOpen: Bool) {
        // Log action in test mode
        if TestingEnvironment.shared.isTestMode {
            ActionLogger.shared.log("element_clicked", context: [
                "text": result.element.title ?? "no-title",
                "click_type": "normal",
                "keep_open": keepOpen ? "true" : "false"
            ])
        }

        // Call callback - overlay visibility managed by clickElement
        onElementSelected?(result.element, .normal, keepOpen)
    }

    func selectElementWithModifiers(_ result: SearchResult, modifiers: NSEvent.ModifierFlags) {
        debugLog("🎹 selectElementWithModifiers called with modifiers: \(modifiers)")

        let clickType: ClickType
        if modifiers.contains(.command) {
            clickType = .cmdClick
            debugLog("   → Detected Cmd+Return: using cmdClick")
        } else if modifiers.contains(.option) {
            clickType = .rightClick
            debugLog("   → Detected Alt+Return: using rightClick")
        } else {
            clickType = .normal
            debugLog("   → No special modifiers: using normal click")
        }

        // Log action in test mode
        if TestingEnvironment.shared.isTestMode {
            let clickTypeString = clickType == .cmdClick ? "cmdClick" : (clickType == .rightClick ? "rightClick" : "normal")
            let modifiersString = modifiers.contains(.command) ? "command" : (modifiers.contains(.option) ? "option" : "none")
            ActionLogger.shared.log("element_clicked", context: [
                "text": result.element.title ?? "no-title",
                "click_type": clickTypeString,
                "modifiers": modifiersString
            ])
        }

        onElementSelected?(result.element, clickType, false)
    }

    func rescan() {
        guard isVisible else {
            debugLog("⚠️ rescan() called but overlay not visible")
            return
        }

        debugLog("🔄 rescan() called - preserving search query: '\(searchQuery)'")

        // Log rescan request
        EventLogger.shared.log(.rescanRequested(preservedQuery: searchQuery))

        // Save current search query
        let savedQuery = searchQuery

        // Set loading state but DON'T clear search or results yet
        isLoading = true

        // Force a fresh extraction (bypass cache)
        extractor.invalidateCache()

        // Use stored target app
        let targetForRescan = currentTargetApp

        if targetForRescan == nil {
            debugLog("⚠️ No target app available for rescan!")
            isLoading = false
            return
        }

        debugLog("🎯 Rescanning app: \(targetForRescan?.bundleIdentifier ?? "unknown")")

        // Extract elements
        Task {
            let result = await extractor.extractElements(targetApp: targetForRescan)

            await MainActor.run {
                isLoading = false

                switch result {
                case .success(let (elements, context)):
                    self.currentError = nil

                    // Apply context-aware filtering
                    let (filteredElements, startIndex) = self.filterEngine.filter(elements, context: context)
                    self.allElements = filteredElements
                    self.shortcutStartIndex = startIndex

                    debugLog("🔄 Rescanned: \(elements.count) elements -> \(filteredElements.count) after filtering from \(targetForRescan?.bundleIdentifier ?? "unknown")")
                    debugLog("   Shortcut start index: \(startIndex)")

                    // Restore search query and update results
                    self.searchQuery = savedQuery
                    self.updateResults()

                case .failure(let error):
                    self.currentError = error
                }
            }
        }
    }

    // Cached wrapper for hasVisibleTextChild
    private func hasVisibleTextChildCached(element: AXUIElement, matchingTitle title: String) -> Bool {
        // Create cache key from element pointer and title
        let elementPtr = Unmanaged.passUnretained(element).toOpaque()
        let cacheKey = "\(elementPtr)-\(title)"

        // Check cache first (with TTL)
        if let cached = cacheRepository.getVisibleText(key: cacheKey) {
            return cached
        }

        // Compute and cache result
        let result = hasVisibleTextChild(element: element, matchingTitle: title, depth: 0, maxDepth: 2)
        cacheRepository.setVisibleText(key: cacheKey, value: result)
        return result
    }

    // Get parent role with caching
    private func getParentRole(_ element: AXUIElement) -> String? {
        let elementPtr = Unmanaged.passUnretained(element).toOpaque()
        let key = Int(bitPattern: elementPtr)

        // Check cache first (with TTL)
        if let cached = cacheRepository.getParentRole(key: key) {
            return cached
        }

        // Fetch parent
        var parentValue: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXParentAttribute as CFString, &parentValue) == .success else {
            cacheRepository.setParentRole(key: key, value: nil)
            return nil
        }

        // Fetch parent role
        let parent = parentValue as! AXUIElement
        var parentRoleValue: AnyObject?
        if AXUIElementCopyAttributeValue(parent, kAXRoleAttribute as CFString, &parentRoleValue) == .success,
           let parentRole = parentRoleValue as? String {
            cacheRepository.setParentRole(key: key, value: parentRole)
            return parentRole
        }

        cacheRepository.setParentRole(key: key, value: nil)
        return nil
    }

    // Check if element has a child with visible text matching the title
    private func hasVisibleTextChild(element: AXUIElement, matchingTitle title: String, depth: Int = 0, maxDepth: Int = 2) -> Bool {
        // FAST PATH: Check if element is in a list/table/outline context using cached parent role
        // These typically have text labels next to icons, so we should skip them
        if let parentRole = getParentRole(element) {
            // If parent is a Row, Table, Outline, or List, assume this has visible text
            // (e.g., file name next to icon in Finder, email subject in Mail)
            if parentRole == "AXRow" || parentRole == "AXTable" ||
               parentRole == "AXOutline" || parentRole == "AXList" ||
               parentRole == "AXScrollArea" {
                debugLog("    hasVisibleTextChild('\(title)'): ✅ In list context (parent: \(parentRole))")
                return true
            }
        }

        // Get children
        var childrenValue: AnyObject?
        let result = AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenValue)

        guard result == .success, let children = childrenValue as? [AXUIElement] else {
            return false
        }

        // Limit recursion depth for performance
        if depth >= maxDepth {
            return false
        }

        // Check each child recursively (max depth 2 levels for performance)
        for child in children {
            // Check if this child is AXStaticText with matching value
            var roleValue: AnyObject?
            if AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleValue) == .success,
               let role = roleValue as? String {

                // Skip images, graphics - they're not text
                if role == "AXImage" || role == "AXGraphic" {
                    continue
                }

                if role == "AXStaticText" {
                    // Check if value matches title
                    var textValue: AnyObject?
                    if AXUIElementCopyAttributeValue(child, kAXValueAttribute as CFString, &textValue) == .success,
                       let text = textValue as? String,
                       !text.isEmpty {
                        if text.trimmingCharacters(in: .whitespacesAndNewlines) == title.trimmingCharacters(in: .whitespacesAndNewlines) {
                            return true  // Found visible text child matching title
                        }
                    }
                }
            }

            // Recursively check descendants with incremented depth
            if hasVisibleTextChild(element: child, matchingTitle: title, depth: depth + 1, maxDepth: maxDepth) {
                return true
            }
        }

        return false
    }

    private func moveCursorToElement(_ element: UIElement) {
        let centerPoint = CGPoint(
            x: element.frame.origin.x + element.frame.width / 2,
            y: element.frame.origin.y + element.frame.height / 2
        )
        CGWarpMouseCursorPosition(centerPoint)
        debugLog("🖱️ Cursor moved to: \(centerPoint)")
    }

    /// Spatial navigation using 2D position
    func moveSelectionSpatial(direction: NavigationDirection) {
        guard !results.isEmpty else { return }

        // Extract just the elements from results
        let elements = results.map { $0.element }

        // Find next index using spatial algorithm
        if let nextIndex = findNextElementIndex(
            from: elements,
            currentIndex: selectedIndex,
            in: direction
        ) {
            selectedIndex = nextIndex
            // Observer on $selectedIndex automatically calls updateSelection()
            // which handles both visual update and cursor movement

            debugLog("🎯 Spatial nav \(direction): moved to index \(nextIndex)")
        } else {
            debugLog("⚠️ Spatial nav \(direction): no candidate found, staying at \(selectedIndex)")
        }
    }

    /// Select element directly by number (CMD+1 to CMD+5)
    func selectElementByNumber(_ number: Int) {
        if TestingEnvironment.shared.isTestMode {
            ActionLogger.shared.log("key_pressed", context: ["key": "cmd+\(number)"])
        }

        let index = number - 1 // Convert 1-based to 0-based
        guard index >= 0 && index < results.count else {
            debugLog("⚠️ Number \(number) out of range (0-\(results.count))")
            return
        }

        debugLog("🔢 Selecting element \(number) at index \(index)")
        selectElement(results[index], keepOpen: false)
    }

    private func logElementPositions(results: [SearchResult]) {
        let logPath = "/tmp/zaplr-elements.log"
        let debugPath = "/tmp/zaplr-debug.log"
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)

        // Debug: Function was called
        if let debugHandle = FileHandle(forWritingAtPath: debugPath) {
            debugHandle.seekToEndOfFile()
            debugHandle.write("[\(timestamp)] logElementPositions called with \(results.count) results\n".data(using: .utf8)!)
            debugHandle.closeFile()
        } else {
            try? "[\(timestamp)] logElementPositions called with \(results.count) results\n".write(toFile: debugPath, atomically: true, encoding: .utf8)
        }

        // Don't log if no results
        if results.isEmpty {
            if let debugHandle = FileHandle(forWritingAtPath: debugPath) {
                debugHandle.seekToEndOfFile()
                debugHandle.write("[\(timestamp)] Skipping log (empty results)\n".data(using: .utf8)!)
                debugHandle.closeFile()
            }
            return
        }

        var logMessage = "[\(timestamp)] Elements (\(results.count) total)\n"
        logMessage += "─────────────────────────────────────────────────────────\n"

        for (index, result) in results.enumerated() {
            let element = result.element
            let id = index + 1

            logMessage += """
            ID: #\(id)
            Title: \(element.title)
            Role: \(element.role)
            Position: x=\(String(format: "%.1f", element.frame.origin.x)), y=\(String(format: "%.1f", element.frame.origin.y))
            Size: width=\(String(format: "%.1f", element.frame.width)), height=\(String(format: "%.1f", element.frame.height))
            Center: x=\(String(format: "%.1f", element.frame.midX)), y=\(String(format: "%.1f", element.frame.midY))

            """
        }

        logMessage += "─────────────────────────────────────────────────────────\n\n"

        // Debug: About to write
        if let debugHandle = FileHandle(forWritingAtPath: debugPath) {
            debugHandle.seekToEndOfFile()
            debugHandle.write("[\(timestamp)] About to write \(logMessage.count) chars\n".data(using: .utf8)!)
            debugHandle.closeFile()
        }

        // Append to log file
        if let fileHandle = FileHandle(forWritingAtPath: logPath) {
            if let debugHandle = FileHandle(forWritingAtPath: debugPath) {
                debugHandle.seekToEndOfFile()
                debugHandle.write("[\(timestamp)] Using FileHandle (file exists)\n".data(using: .utf8)!)
                debugHandle.closeFile()
            }
            fileHandle.seekToEndOfFile()
            if let data = logMessage.data(using: .utf8) {
                fileHandle.write(data)
                if let debugHandle = FileHandle(forWritingAtPath: debugPath) {
                    debugHandle.seekToEndOfFile()
                    debugHandle.write("[\(timestamp)] Wrote \(data.count) bytes via FileHandle\n".data(using: .utf8)!)
                    debugHandle.closeFile()
                }
            }
            fileHandle.closeFile()
        } else {
            if let debugHandle = FileHandle(forWritingAtPath: debugPath) {
                debugHandle.seekToEndOfFile()
                debugHandle.write("[\(timestamp)] Creating new file\n".data(using: .utf8)!)
                debugHandle.closeFile()
            }
            do {
                try logMessage.write(toFile: logPath, atomically: true, encoding: .utf8)
                if let debugHandle = FileHandle(forWritingAtPath: debugPath) {
                    debugHandle.seekToEndOfFile()
                    debugHandle.write("[\(timestamp)] Successfully created file\n".data(using: .utf8)!)
                    debugHandle.closeFile()
                }
            } catch {
                if let debugHandle = FileHandle(forWritingAtPath: debugPath) {
                    debugHandle.seekToEndOfFile()
                    debugHandle.write("[\(timestamp)] Error creating file: \(error)\n".data(using: .utf8)!)
                    debugHandle.closeFile()
                }
            }
        }

        debugLog("📝 Logged \(results.count) element positions to \(logPath)")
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
                // Always show SearchView (even during loading) so input is immediately available
                SearchView(
                    searchQuery: $controller.searchQuery,
                    results: $controller.results,
                    selectedIndex: $controller.selectedIndex,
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
                    }
                )
            }
        }
    }
}
