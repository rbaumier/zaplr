import Foundation
import ApplicationServices
import Combine
import AppKit

class AccessibilityExtractor {
    private var workspaceObserver: NSObjectProtocol?

    // Property extractor for AX attribute access
    private let propertyExtractor = ElementPropertyExtractor()

    // Special case handlers for app-specific logic
    private lazy var specialCaseHandlers = SpecialCaseHandlers(propertyExtractor: propertyExtractor)

    // Cache management for AXUIElements and UI elements
    private let accessibilityCache = AccessibilityCache()

    // Element deduplication
    private let deduplicator = ElementDeduplicator()

    init() {
        setupWorkspaceObserver()
    }

    // Get cached AXUIElement or create new one
    private func getCachedAppElement(pid: Int32) -> AXUIElement {
        return accessibilityCache.getCachedAppElement(pid: pid)
    }

    private func setupWorkspaceObserver() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.invalidateCache()
            self?.accessibilityCache.cleanupAXCache()
        }
    }

    func checkAccessibilityPermission() -> Bool {
        return AXIsProcessTrusted()
    }

    func extractElements(targetApp: NSRunningApplication? = nil, timeout: TimeInterval = 5.0) async -> Result<(elements: [UIElement], context: FilterContext), AccessibilityError> {
        PerformanceProfiler.shared.start("5a_permission_check")
        guard checkAccessibilityPermission() else {
            EventLogger.shared.log(.extractionFailed(error: "Permission denied"))
            return .failure(.permissionDenied)
        }
        PerformanceProfiler.shared.end("5a_permission_check")

        PerformanceProfiler.shared.start("5b_app_resolution")
        // Use provided target app, or fall back to frontmost app
        guard let focusedApp = targetApp ?? NSWorkspace.shared.frontmostApplication else {
            EventLogger.shared.log(.extractionFailed(error: "No focused app"))
            return .failure(.noFocusedApp)
        }

        let pid = focusedApp.processIdentifier
        let windowID = "\(pid)-\(focusedApp.bundleIdentifier ?? "unknown")"
        PerformanceProfiler.shared.end("5b_app_resolution")

        // Extract URL for browser apps (needed for URL-specific filtering)
        var currentURL: String? = nil
        if let bundleID = focusedApp.bundleIdentifier {
            if Constants.supportedBrowsers.contains(bundleID) {
                currentURL = extractBrowserURL(from: getCachedAppElement(pid: pid))
                debugLog("🌐 Browser URL detected: \(currentURL ?? "unknown")")
            }
        }

        // Debug: write to custom log file (imported from ZaplrApp.swift)
        let logPath = "/tmp/zaplr-debug.log"
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        let logMessage = "[\(timestamp)] 📦 Extracting elements from: \(focusedApp.localizedName ?? "Unknown") (Bundle: \(focusedApp.bundleIdentifier ?? "unknown"), PID: \(pid))\n"
        if let data = logMessage.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: logPath) {
                if let fileHandle = FileHandle(forWritingAtPath: logPath) {
                    fileHandle.seekToEndOfFile()
                    fileHandle.write(data)
                    fileHandle.closeFile()
                }
            } else {
                try? data.write(to: URL(fileURLWithPath: logPath))
            }
        }

        // Enhanced logging: Track target app for investigation
        debugLog("🎯 Target app: \(focusedApp.bundleIdentifier ?? "unknown") (\(focusedApp.localizedName ?? "Unknown"))")

        // Log extraction start
        EventLogger.shared.log(.extractionStarted(targetApp: focusedApp.bundleIdentifier ?? "unknown"))

        PerformanceProfiler.shared.start("5c_cache_lookup")
        // Check cache
        if let cached = cache[windowID],
           Date().timeIntervalSince(cached.timestamp) < cacheTimeout {
            print("Cache hit for window: \(windowID)")
            PerformanceProfiler.shared.end("5c_cache_lookup")

            // Create FilterContext for cached elements
            let filterContext = FilterContext(
                app: focusedApp,
                url: currentURL,
                windowTitle: nil
            )
            return .success((elements: cached.elements, context: filterContext))
        }

        print("Cache miss - extracting elements for window: \(windowID)")
        PerformanceProfiler.shared.end("5c_cache_lookup")

        PerformanceProfiler.shared.start("5d_ax_window_fetch")
        let extractStart = CFAbsoluteTimeGetCurrent()
        // Task 4: Use cached AXUIElement
        let appElement = getCachedAppElement(pid: pid)

        // Get the focused window first, to only extract from it
        // OPTIMIZATION: Try focused window first, but if that's slow or fails, try getting all windows
        var focusedWindowElement: AXUIElement?
        var windowFrame: CGRect?

        // Try focused window with a quick timeout check
        if let focusedWindowValue = getAttribute(element: appElement, attribute: kAXFocusedWindowAttribute) {
            focusedWindowElement = (focusedWindowValue as! AXUIElement)
        } else {
            // Fallback: Get first visible window from windows list
            // This is faster than waiting for focused window on some apps
            if let windows = getAttribute(element: appElement, attribute: kAXWindowsAttribute) as? [AXUIElement],
               let firstWindow = windows.first {
                focusedWindowElement = firstWindow
                debugLog("💡 Using first window from windows list (focused window unavailable)")
            }
        }

        if focusedWindowElement != nil {
            // Get window frame for visibility filtering
            var point = CGPoint.zero
            var rectSize = CGSize.zero
            if let position = getAttribute(element: focusedWindowElement!, attribute: kAXPositionAttribute) {
                AXValueGetValue(position as! AXValue, .cgPoint, &point)
            }
            if let size = getAttribute(element: focusedWindowElement!, attribute: kAXSizeAttribute) {
                AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
            }
            windowFrame = CGRect(origin: point, size: rectSize)

            let logMessage = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] ✅ Found focused window for PID \(pid) at \(windowFrame!)\n"
            if let data = logMessage.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                    if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                        fileHandle.seekToEndOfFile()
                        fileHandle.write(data)
                        fileHandle.closeFile()
                    }
                }
            }
        } else {
            let logMessage = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] ⚠️ No focused window found for PID \(pid), extracting from entire app\n"
            if let data = logMessage.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                    if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                        fileHandle.seekToEndOfFile()
                        fileHandle.write(data)
                        fileHandle.closeFile()
                    }
                }
            }
        }

        // Extract from entire app to capture all UI elements (tabs, address bar, menus, etc.)
        let sourceElement = appElement
        PerformanceProfiler.shared.end("5d_ax_window_fetch")

        // Check the role of the source element to see which path will be taken
        if let role = getAttribute(element: sourceElement, attribute: kAXRoleAttribute) as? String {
            if role == AXRole.webArea.rawValue {
                debugLog("📍 Source element is WebArea - will use WebArea extraction")
            } else {
                debugLog("📍 Source element is \(role) - will use recursive extraction")
            }
        }

        PerformanceProfiler.shared.start("5e_recursive_extraction")
        let recursiveStart = CFAbsoluteTimeGetCurrent()
        let rawElements = await extractElementsRecursive(from: sourceElement, windowFrame: windowFrame, timeout: timeout, bundleIdentifier: focusedApp.bundleIdentifier)
        let recursiveTime = (CFAbsoluteTimeGetCurrent() - recursiveStart) * 1000
        PerformanceProfiler.shared.end("5e_recursive_extraction")

        debugLog("🔍 Raw extraction: \(rawElements.count) elements from \(focusedApp.bundleIdentifier ?? "unknown")")
        debugLog("⏱️ Recursive extraction: \(String(format: "%.1f", recursiveTime))ms")
        if rawElements.isEmpty {
            debugLog("⚠️ No elements extracted - possible causes:")
            debugLog("   - App has no accessibility elements")
            debugLog("   - Timeout too short (\(timeout)s)")
            debugLog("   - Focused window not found")
            debugLog("   - WebArea extraction failed")
        }

        PerformanceProfiler.shared.start("5f_deduplication")
        // Deduplicate elements with same title AND frame
        // Multiple AX elements can point to the same visual element
        let dedupeStart = CFAbsoluteTimeGetCurrent()
        let elements = deduplicateElements(rawElements)
        let dedupeTime = (CFAbsoluteTimeGetCurrent() - dedupeStart) * 1000
        debugLog("⏱️ Deduplication: \(String(format: "%.1f", dedupeTime))ms")
        PerformanceProfiler.shared.end("5f_deduplication")

        // Debug: log what was extracted
        let countLogMessage = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] 📊 Extracted \(rawElements.count) raw elements -> \(elements.count) after deduplication\n"
        if let data = countLogMessage.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                    fileHandle.seekToEndOfFile()
                    fileHandle.write(data)
                    fileHandle.closeFile()
                }
            }
        }

        // Debug: log first 10 element titles
        for (index, element) in elements.prefix(10).enumerated() {
            let elementLogMessage = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))]   Element \(index + 1): \(element.title) (role: \(element.role))\n"
            if let data = elementLogMessage.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                    if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                        fileHandle.seekToEndOfFile()
                        fileHandle.write(data)
                        fileHandle.closeFile()
                    }
                }
            }
        }

        // Update cache
        cache[windowID] = CachedElements(elements: elements, timestamp: Date(), windowID: windowID)

        let extractTime = (CFAbsoluteTimeGetCurrent() - extractStart) * 1000
        debugLog("⏱️ Extraction complete: \(elements.count) elements in \(String(format: "%.1f", extractTime))ms")

        // Log extraction completion
        EventLogger.shared.log(.extractionCompleted(elementsCount: elements.count, duration: extractTime / 1000.0))

        // Log summary of all extracted elements
        debugLog("📊 === EXTRACTION SUMMARY ===")
        debugLog("   Total elements: \(elements.count)")
        for (index, element) in elements.enumerated() {
            debugLog("   [\(index + 1)] '\(element.title)' (\(element.role)) - x:\(String(format: "%.1f", element.frame.origin.x)) y:\(String(format: "%.1f", element.frame.origin.y)) w:\(String(format: "%.1f", element.frame.width)) h:\(String(format: "%.1f", element.frame.height))")
        }
        debugLog("========================")

        // Create FilterContext for filtering strategies
        let filterContext = FilterContext(
            app: focusedApp,
            url: currentURL,
            windowTitle: nil  // Can be added later if needed
        )

        return .success((elements: elements, context: filterContext))
    }

    private func deduplicateElements(_ elements: [UIElement]) -> [UIElement] {
        return deduplicator.deduplicate(elements)
    }

    private func extractElementsRecursive(from element: AXUIElement, windowFrame: CGRect?, timeout: TimeInterval, bundleIdentifier: String? = nil, depth: Int = 0, isInMainContent: Bool = false) async -> [UIElement] {
        let startTime = Date()
        var elements: [UIElement] = []

        // OPTIMIZATION: Limit recursion depth to avoid traversing entire tree
        // Protection against pathological cases with infinite UI structures
        let maxDepth = 20  // Increased from 15 to 20 for deeper UI trees
        if depth > maxDepth {
            return []
        }

        // MEGA-BATCH OPTIMIZATION: Fetch ALL attributes in ONE IPC call
        // This reduces IPC calls from 3 per element to 1 per element (3x faster!)
        // Cost of IPC roundtrip >> cost of fetching extra attributes
        let attrs = getAttributes(element: element, attributes: [
            kAXRoleAttribute,
            kAXChildrenAttribute,
            kAXTitleAttribute,
            kAXValueAttribute,
            kAXPositionAttribute,
            kAXSizeAttribute,
            kAXHiddenAttribute
        ])

        // Extract role from batched attributes
        guard let role = attrs[kAXRoleAttribute] as? String else {
            debugLog("   ⚠️ Element has no role attribute - skipping")
            return []
        }

        // SEMANTIC PRUNING: Skip elements that never contain clickable content
        // This eliminates entire subtrees from traversal (50-80% fewer IPC calls!)
        let ignoredRoles = [
            "AXMenuBar", "AXMenu", "AXMenuItem", "AXMenuBarItem",  // Menu elements (original)
            "AXScrollBar",           // Scroll bars
            "AXSplitter",            // View splitters (draggable dividers)
            // Note: AXSplitGroup removed - it's the main content container in Finder!
            "AXToolbar"              // Toolbars (rarely contain interesting clickables)
        ]

        if ignoredRoles.contains(role) {
            debugLog("   ✂️ IGNORED: \(role) (semantic pruning)")
            return []
        }

        // GEOMETRIC PRUNING: Skip elements entirely outside the window frame
        // If a container is off-screen, ALL its children are too (massive IPC savings!)
        // IMPORTANT: Don't prune the root AXApplication element - it may have an invalid frame
        if let windowFrame = windowFrame, role != "AXApplication" {
            // Extract element's frame from batched attributes
            if let position = attrs[kAXPositionAttribute],
               let size = attrs[kAXSizeAttribute] {
                var point = CGPoint.zero
                var rectSize = CGSize.zero
                AXValueGetValue(position as! AXValue, .cgPoint, &point)
                AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
                let elementFrame = CGRect(origin: point, size: rectSize)

                // If element doesn't intersect window, skip entire subtree!
                // This is the KEY optimization - stops recursion into invisible branches
                if !windowFrame.intersects(elementFrame) && elementFrame != .zero {
                    debugLog("   ✂️ PRUNED: \(role) off-screen at \(elementFrame) (window: \(windowFrame))")
                    return []
                }
            }
        }

        // Log every element type we encounter (for Finder debugging)
        debugLog("🔎 Checking element: role=\(role), depth=\(depth), isInMainContent=\(isInMainContent)")

        // MAIN CONTENT DETECTION: When we encounter AXWebArea, mark all descendants as main content
        // This is the structural marker for web content in browsers
        var currentIsInMainContent = isInMainContent
        if role == AXRole.webArea.rawValue {
            currentIsInMainContent = true
            let logMessage = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] 🌐 Found AXWebArea, extracting web elements (main content)...\n"
            if let data = logMessage.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                    if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                        fileHandle.seekToEndOfFile()
                        fileHandle.write(data)
                        fileHandle.closeFile()
                    }
                }
            }
            debugLog("📍 Using WebArea extraction path - marking all descendants as main content")
        }

        // Special handling for WebArea - use search predicates for web content
        if role == "AXWebArea" {
            if let webElements = extractWebAreaElements(from: element) {
                let countMsg = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] ✨ Extracted \(webElements.count) web elements\n"
                if let data = countMsg.data(using: .utf8) {
                    if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                        if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                            fileHandle.seekToEndOfFile()
                            fileHandle.write(data)
                            fileHandle.closeFile()
                        }
                    }
                }
                elements.append(contentsOf: webElements)
            } else {
                let failMsg = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] ⚠️ WebArea extraction returned nil\n"
                if let data = failMsg.data(using: .utf8) {
                    if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                        if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                            fileHandle.seekToEndOfFile()
                            fileHandle.write(data)
                            fileHandle.closeFile()
                        }
                    }
                }
            }
            return elements
        }

        // Check if element is clickable (using role already fetched above)
        let clickableRoles = ["AXButton", "AXLink", "AXMenuItem", "AXPopUpButton",
                              "AXCheckBox", "AXRadioButton", "AXTextField", "AXTextArea",
                              "AXRow", "AXStaticText"]

        // Try to extract element if it's a clickable role
        if clickableRoles.contains(role) {
            if let uiElement = tryExtractElement(from: element, role: role, attrs: attrs, bundleIdentifier: bundleIdentifier, isInMainContent: currentIsInMainContent) {
                elements.append(uiElement)
            }
        }

        // Check timeout
        if Date().timeIntervalSince(startTime) > timeout {
            return elements
        }

        // Recursively get children (already fetched in mega-batch above!)
        if let children = attrs[kAXChildrenAttribute] as? [AXUIElement] {
            if children.count > 0 {
                debugLog("   → Element \(role) has \(children.count) children, recursing...")
                // NEW: Log ALL child roles BEFORE processing to identify which ones are being filtered
                for (i, child) in children.enumerated() {
                    if let childRole = getAttribute(element: child, attribute: kAXRoleAttribute) as? String {
                        debugLog("      📋 Child \(i+1)/\(children.count): \(childRole)")
                    } else {
                        debugLog("      ⚠️ Child \(i+1)/\(children.count): NO ROLE!")
                    }
                }
            }

            // FINDER SPECIAL CASE: Handle AXRow elements specially (only extract first AXCell)
            if await handleFinderRow(children, elements: &elements, role: role, bundleIdentifier: bundleIdentifier, windowFrame: windowFrame, timeout: timeout, startTime: startTime, depth: depth, isInMainContent: currentIsInMainContent) {
                return elements
            }

            for (index, child) in children.enumerated() {
                if Date().timeIntervalSince(startTime) > timeout {
                    debugLog("   ⏱️ Timeout reached at depth \(depth)")
                    break
                }
                elements.append(contentsOf: await extractElementsRecursive(from: child, windowFrame: windowFrame, timeout: timeout - Date().timeIntervalSince(startTime), bundleIdentifier: bundleIdentifier, depth: depth + 1, isInMainContent: currentIsInMainContent))
            }
        } else {
            if role != "AXStaticText" {  // Don't log for common leaf nodes
                debugLog("   → Element \(role) has no children")
            }
        }

        return elements
    }

    // Special case handler methods moved to SpecialCaseHandlers class below
    // Delegate calls to specialCaseHandlers instance
    private func extractWebAreaElements(from webArea: AXUIElement) -> [UIElement]? {
        return specialCaseHandlers.extractWebAreaElements(from: webArea)
    }

    // Property extraction methods moved to ElementPropertyExtractor class below
    // Delegate calls to propertyExtractor instance
    private func createUIElement(from axElement: AXUIElement) -> UIElement? {
        return propertyExtractor.createUIElement(from: axElement)
    }

    private func getParameterizedAttribute(element: AXUIElement, attribute: String, parameter: CFTypeRef) -> AnyObject? {
        return propertyExtractor.getParameterizedAttribute(element: element, attribute: attribute, parameter: parameter)
    }

    private func getAttribute(element: AXUIElement, attribute: String) -> AnyObject? {
        return propertyExtractor.getAttribute(element: element, attribute: attribute)
    }

    private func getAttributes(element: AXUIElement, attributes: [String]) -> [String: AnyObject] {
        return propertyExtractor.getAttributes(element: element, attributes: attributes)
    }

    func invalidateCache() {
        accessibilityCache.invalidateCache()
    }

    // MARK: - Helper Methods for extractElementsRecursive

    /// Handle Finder AXRow special case: only extract first AXCell (file name)
    /// Returns true if handled (caller should return immediately), false otherwise
    private func handleFinderRow(_ children: [AXUIElement], elements: inout [UIElement], role: String, bundleIdentifier: String?, windowFrame: CGRect?, timeout: TimeInterval, startTime: Date, depth: Int, isInMainContent: Bool) async -> Bool {
        // Check if this is a Finder AXRow
        guard bundleIdentifier == Constants.finderBundleID && role == AXRole.row.rawValue else {
            return false
        }

        debugLog("   🗂️ FINDER ROW: Only extracting first cell (file name)")

        // Find the first AXCell child
        if let firstCell = children.first(where: { child in
            if let childRole = getAttribute(element: child, attribute: kAXRoleAttribute) as? String {
                return childRole == AXRole.cell.rawValue
            }
            return false
        }) {
            // Only recurse into the first cell (which contains the file name)
            elements.append(contentsOf: await extractElementsRecursive(from: firstCell, windowFrame: windowFrame, timeout: timeout - Date().timeIntervalSince(startTime), bundleIdentifier: bundleIdentifier, depth: depth + 1, isInMainContent: isInMainContent))
        }

        // Indicate that special handling was done - caller should return
        return true
    }

    /// Try to extract a UI element from an AXUIElement if it meets inclusion criteria
    /// Returns nil if element should be skipped (window controls, hidden, too small, Finder row containers)
    private func tryExtractElement(from element: AXUIElement, role: String, attrs: [String: AnyObject], bundleIdentifier: String?, isInMainContent: Bool) -> UIElement? {
        // Get subrole for filtering
        let subrole = getAttribute(element: element, attribute: kAXSubroleAttribute) as? String
        let windowControlSubroles = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]

        // FILTER 1: Skip window control buttons
        if let subrole = subrole, windowControlSubroles.contains(subrole) {
            debugLog("   ✂️ FILTERED: Window control button (\(subrole)) - skipping extraction")
            return nil
        }

        // FILTER 2: Skip hidden elements
        if let hidden = attrs[kAXHiddenAttribute] as? Bool, hidden {
            debugLog("   ✂️ FILTERED: Hidden element - skipping extraction")
            return nil
        }

        // Extract title from various sources
        var title: String? = nil

        // PRIORITY 1: Try Title, Value, Description, Help attributes
        title = attrs[kAXTitleAttribute] as? String
        if title == nil || title?.isEmpty == true {
            title = attrs[kAXValueAttribute] as? String
        }
        if title == nil || title?.isEmpty == true {
            title = getAttribute(element: element, attribute: kAXDescriptionAttribute) as? String
        }
        if title == nil || title?.isEmpty == true {
            title = getAttribute(element: element, attribute: kAXHelpAttribute) as? String
        }

        // PRIORITY 2: Try to get title from children
        if (title == nil || title?.isEmpty == true), let children = attrs[kAXChildrenAttribute] as? [AXUIElement], !children.isEmpty {
            for child in children {
                if let childTitle = getAttribute(element: child, attribute: kAXTitleAttribute) as? String, !childTitle.isEmpty {
                    title = childTitle
                    debugLog("   📝 Got title from child: '\(childTitle)'")
                    break
                } else if let childValue = getAttribute(element: child, attribute: kAXValueAttribute) as? String, !childValue.isEmpty {
                    title = childValue
                    debugLog("   📝 Got value from child: '\(childValue)'")
                    break
                }
            }
        }

        // PRIORITY 3: Check subrole, then role as fallback
        if title == nil || title?.isEmpty == true {
            if let subrole = subrole {
                title = subrole.replacingOccurrences(of: "AX", with: "")
                debugLog("   📝 No title found, using subrole: '\(title!)'")
            } else {
                title = role.replacingOccurrences(of: "AX", with: "")
                debugLog("   📝 No title found, using role as fallback: '\(title!)'")
            }
        }

        // Extract position and size
        var point = CGPoint.zero
        var rectSize = CGSize.zero

        if let position = attrs[kAXPositionAttribute] {
            AXValueGetValue(position as! AXValue, .cgPoint, &point)
        }

        if let size = attrs[kAXSizeAttribute] {
            AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
        }

        let frame = CGRect(origin: point, size: rectSize)

        // FILTER 3: Size check - minimum 5x5 pixels
        let meetsMinimumSize = frame.width >= 5 && frame.height >= 5

        // FILTER 4: Finder row containers should not be added (but their children will be extracted)
        let isFinderRowContainer = bundleIdentifier == Constants.finderBundleID &&
                                   (role == AXRole.row.rawValue || role == AXRole.outlineRow.rawValue)

        debugLog("📦 Element: '\(title ?? "NO TITLE")' (\(role)) - x:\(String(format: "%.1f", frame.origin.x)) y:\(String(format: "%.1f", frame.origin.y)) w:\(String(format: "%.1f", frame.width)) h:\(String(format: "%.1f", frame.height)) - \(meetsMinimumSize && !isFinderRowContainer ? "✅ INCLUDED" : "❌ FILTERED (\(isFinderRowContainer ? "Finder AXRow container" : "too small"))")")

        // Only return element if it meets all criteria
        guard meetsMinimumSize && !isFinderRowContainer else {
            return nil
        }

        return UIElement(title: title!, role: role, frame: frame, axElement: element, isFromMainContent: isInMainContent)
    }

    deinit {
        if let observer = workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    // MARK: - URL Extraction for Browsers (delegated to SpecialCaseHandlers)

    private func extractBrowserURL(from appElement: AXUIElement) -> String? {
        return specialCaseHandlers.extractBrowserURL(from: appElement)
    }
}

// MARK: - Element Property Extractor

/// Handles extraction of properties from AXUIElement objects
/// Provides clean interface for Accessibility API attribute access
class ElementPropertyExtractor {

    // MARK: - Attribute Access

    /// Get a parameterized attribute value from an AXUIElement
    func getParameterizedAttribute(element: AXUIElement, attribute: String, parameter: CFTypeRef) -> AnyObject? {
        var value: AnyObject?
        let result = AXUIElementCopyParameterizedAttributeValue(element, attribute as CFString, parameter, &value)
        return result == .success ? value : nil
    }

    /// Get a single attribute value from an AXUIElement
    func getAttribute(element: AXUIElement, attribute: String) -> AnyObject? {
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return result == .success ? value : nil
    }

    /// OPTIMIZATION: Batch attribute retrieval - single IPC roundtrip for all attributes
    func getAttributes(element: AXUIElement, attributes: [String]) -> [String: AnyObject] {
        var dict: [String: AnyObject] = [:]

        // Use AXUIElementCopyMultipleAttributeValues for single IPC call
        let cfAttributes = attributes as CFArray
        var cfValues: CFArray?

        let result = AXUIElementCopyMultipleAttributeValues(element, cfAttributes, AXCopyMultipleAttributeOptions(rawValue: 0), &cfValues)

        if result == .success, let values = cfValues as? [AnyObject] {
            // Map attributes to values
            for (index, attribute) in attributes.enumerated() where index < values.count {
                // Check if value is not kCFNull (indicates attribute doesn't exist)
                if CFGetTypeID(values[index]) != CFNullGetTypeID() {
                    dict[attribute] = values[index]
                }
            }
        }

        return dict
    }

    // MARK: - UI Element Creation

    /// Create a UIElement from an AXUIElement by extracting its properties
    /// Returns nil if the element has no displayable text
    func createUIElement(from axElement: AXUIElement) -> UIElement? {
        guard let role = getAttribute(element: axElement, attribute: kAXRoleAttribute) as? String else {
            return nil
        }

        // Try to get title, description, or value
        var title = ""
        var foundAttribute = ""

        if let titleStr = getAttribute(element: axElement, attribute: kAXTitleAttribute) as? String, !titleStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = titleStr.trimmingCharacters(in: .whitespacesAndNewlines)
            foundAttribute = "title"
        } else if let descStr = getAttribute(element: axElement, attribute: kAXDescriptionAttribute) as? String, !descStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = descStr.trimmingCharacters(in: .whitespacesAndNewlines)
            foundAttribute = "desc"
        } else if let valueStr = getAttribute(element: axElement, attribute: kAXValueAttribute) as? String, !valueStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = valueStr.trimmingCharacters(in: .whitespacesAndNewlines)
            foundAttribute = "value"
        }

        if title.isEmpty {
            // Debug: log why element was filtered
            debugLog("❌ Filtered [\(role)] - no text found")
            return nil
        }

        var point = CGPoint.zero
        var rectSize = CGSize.zero

        if let position = getAttribute(element: axElement, attribute: kAXPositionAttribute) {
            AXValueGetValue(position as! AXValue, .cgPoint, &point)
        }

        if let size = getAttribute(element: axElement, attribute: kAXSizeAttribute) {
            AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
        }

        let frame = CGRect(origin: point, size: rectSize)

        // Web elements are always from main content
        return UIElement(title: title, role: role, frame: frame, axElement: axElement, isFromMainContent: true)
    }
}

// MARK: - Special Case Handlers

/// Handles application-specific extraction logic
/// Browser URL extraction and WebArea handling
class SpecialCaseHandlers {
    private let propertyExtractor: ElementPropertyExtractor

    init(propertyExtractor: ElementPropertyExtractor) {
        self.propertyExtractor = propertyExtractor
    }

    // MARK: - Browser URL Extraction

    /// Extract current URL from browser application
    func extractBrowserURL(from appElement: AXUIElement) -> String? {
        // Try multiple strategies to get the current URL

        // Strategy 1: Safari and Chrome - AXDocument attribute on focused window
        if let focusedWindowValue = propertyExtractor.getAttribute(element: appElement, attribute: kAXFocusedWindowAttribute),
           let focusedWindow = (focusedWindowValue as! AXUIElement) as AXUIElement?,
           let document = propertyExtractor.getAttribute(element: focusedWindow, attribute: "AXDocument") as? String {
            return document
        }

        // Strategy 2: Try getting URL from address bar
        if let windows = propertyExtractor.getAttribute(element: appElement, attribute: kAXWindowsAttribute) as? [AXUIElement],
           let firstWindow = windows.first {
            if let url = findURLInWindow(firstWindow) {
                return url
            }
        }

        return nil
    }

    /// Search for URL in window hierarchy (address bar)
    private func findURLInWindow(_ window: AXUIElement) -> String? {
        // Search for text field containing URL (address bar)
        guard let children = propertyExtractor.getAttribute(element: window, attribute: kAXChildrenAttribute) as? [AXUIElement] else {
            return nil
        }

        for child in children {
            // Check if this is a text field with a URL
            if let role = propertyExtractor.getAttribute(element: child, attribute: kAXRoleAttribute) as? String,
               role == AXRole.textField.rawValue,
               let value = propertyExtractor.getAttribute(element: child, attribute: kAXValueAttribute) as? String,
               (value.starts(with: "http://") || value.starts(with: "https://")) {
                return value
            }

            // Recurse one level (for toolbar containers)
            if let url = findURLInWindow(child) {
                return url
            }
        }

        return nil
    }

    // MARK: - WebArea Extraction

    /// Extract UI elements from WebArea using AX search predicates
    func extractWebAreaElements(from webArea: AXUIElement) -> [UIElement]? {
        // Use AXSearchPredicate to query for web elements
        // This is the key to extracting elements from web content!
        let query: [String: Any] = [
            "AXDirection": "AXDirectionNext",
            "AXImmediateDescendantsOnly": false,
            "AXResultsLimit": -1,
            "AXVisibleOnly": true
        ]

        let searchKeys = [
            "AXButtonSearchKey",
            "AXCheckBoxSearchKey",
            "AXControlSearchKey",
            "AXGraphicSearchKey",
            "AXLinkSearchKey",
            "AXRadioGroupSearchKey",
            "AXTextFieldSearchKey"
        ]

        var elements: [UIElement] = []

        // Try multi-key search first (WebKit style)
        var multiSearchQuery = query
        multiSearchQuery["AXSearchKey"] = searchKeys

        if let rawElements = propertyExtractor.getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: multiSearchQuery as CFTypeRef) as? [AXUIElement] {
            let filteredElements = rawElements.compactMap { propertyExtractor.createUIElement(from: $0) }

            // Debug log
            debugLog("🔍 Multi-key: \(rawElements.count) raw -> \(filteredElements.count) filtered")

            elements = filteredElements
            if !elements.isEmpty {
                return elements
            }
        }

        // Fallback: single-key searches (Chromium style)
        for searchKey in searchKeys {
            var singleSearchQuery = query
            singleSearchQuery["AXSearchKey"] = searchKey

            if let rawElements = propertyExtractor.getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: singleSearchQuery as CFTypeRef) as? [AXUIElement] {
                elements.append(contentsOf: rawElements.compactMap { propertyExtractor.createUIElement(from: $0) })
            }
        }

        return elements.isEmpty ? nil : elements
    }
}

// MARK: - Accessibility Cache

/// Manages caching of AXUIElements and extracted UI elements
/// Provides TTL-based cache with automatic cleanup
class AccessibilityCache {
    // UI Elements cache with timestamp
    private var elementsCache: [String: CachedElements] = [:]
    private let elementsCacheTimeout: TimeInterval = 5.0

    // AXUIElement cache per PID with 30s TTL
    private var axElementCache: [Int32: (element: AXUIElement, timestamp: Date)] = [:]
    private let axCacheTTL: TimeInterval = 30.0

    struct CachedElements {
        let elements: [UIElement]
        let timestamp: Date
        let windowID: String
    }

    // MARK: - AXUIElement Cache

    /// Get cached AXUIElement or create new one
    func getCachedAppElement(pid: Int32) -> AXUIElement {
        // Check cache
        if let cached = axElementCache[pid],
           Date().timeIntervalSince(cached.timestamp) < axCacheTTL {
            debugLog("💾 AXUIElement cache hit for PID \(pid)")
            return cached.element
        }

        // Create new
        let element = AXUIElementCreateApplication(pid)
        axElementCache[pid] = (element, Date())
        debugLog("🆕 AXUIElement created for PID \(pid)")
        return element
    }

    /// Clear old AX cache entries (keep last 5)
    func cleanupAXCache() {
        if axElementCache.count > 5 {
            let sortedByTime = axElementCache.sorted { $0.value.timestamp > $1.value.timestamp }
            let keepEntries = sortedByTime.prefix(5).map { ($0.key, $0.value) }
            axElementCache = Dictionary(uniqueKeysWithValues: keepEntries)
        }
    }

    // MARK: - UI Elements Cache

    /// Invalidate all cached elements
    func invalidateCache() {
        debugLog("Cache invalidated")
        elementsCache.removeAll()
    }

    /// Get cached UI elements if valid
    func getCachedElements(key: String) -> CachedElements? {
        guard let cached = elementsCache[key],
              Date().timeIntervalSince(cached.timestamp) < elementsCacheTimeout else {
            return nil
        }
        return cached
    }

    /// Store UI elements in cache
    func setCachedElements(key: String, elements: CachedElements) {
        elementsCache[key] = elements
    }
}

// MARK: - Element Deduplicator

/// Handles deduplication of UI elements based on title, role, and frame
/// Uses rounded frame values to handle floating-point precision
class ElementDeduplicator {
    /// Remove duplicates where multiple AX elements have the same title, role AND frame
    func deduplicate(_ elements: [UIElement]) -> [UIElement] {
        var seen = Set<String>()
        var uniqueElements: [UIElement] = []
        var duplicateCount = 0

        for element in elements {
            // Create unique key from title, role and frame
            // Include role to distinguish between different element types at the same position
            // Round frame values to avoid floating-point precision issues
            let x = round(element.frame.origin.x * 10) / 10
            let y = round(element.frame.origin.y * 10) / 10
            let w = round(element.frame.width * 10) / 10
            let h = round(element.frame.height * 10) / 10
            let key = "\(element.title)|\(element.role)|\(x)|\(y)|\(w)|\(h)"

            if !seen.contains(key) {
                seen.insert(key)
                uniqueElements.append(element)
            } else {
                duplicateCount += 1
                debugLog("🔄 Duplicate found: '\(element.title)' [\(element.role)] at \(element.frame)")
                debugLog("   Key: \(key)")
            }
        }

        if duplicateCount > 0 {
            debugLog("📊 Deduplication: \(elements.count) -> \(uniqueElements.count) (removed \(duplicateCount) duplicates)")
        }

        return uniqueElements
    }
}

enum AccessibilityError: Error {
    case permissionDenied
    case noFocusedApp
    case extractionTimeout
}
