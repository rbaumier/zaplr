import Foundation
import ApplicationServices
import Combine
import AppKit

// MARK: - Extraction Coordinator

/// Progress events emitted during extraction
enum ExtractionProgressEvent {
    case extractionStarted(targetApp: String?)
    case extractionCompleted(elementCount: Int, duration: TimeInterval)
    case filteringCompleted(originalCount: Int, filteredCount: Int)
    case extractionFailed(error: AccessibilityError)
    case extractionRetrying(attempt: Int, error: AccessibilityError, delay: TimeInterval)
}

/// Observer protocol for extraction progress
protocol ExtractionProgressObserver: AnyObject {
    func extractionProgress(_ event: ExtractionProgressEvent)
}

/// Result of filtered extraction
struct FilteredExtractionResult {
    let elements: [UIElement]
    let startIndex: Int
    let context: FilterContext
    let originalCount: Int
}

/// Retry configuration for error recovery
struct RetryConfig {
    let maxAttempts: Int
    let initialDelay: TimeInterval
    let backoffMultiplier: Double
    let shouldRetry: (AccessibilityError) -> Bool

    static var `default`: RetryConfig {
        RetryConfig(
            maxAttempts: 3,
            initialDelay: 0.1, // 100ms initial delay
            backoffMultiplier: 2.0, // Exponential backoff: 100ms, 200ms, 400ms
            shouldRetry: { $0.isRecoverable }
        )
    }

    static var aggressive: RetryConfig {
        RetryConfig(
            maxAttempts: 5,
            initialDelay: 0.05,
            backoffMultiplier: 1.5,
            shouldRetry: { $0.isRecoverable }
        )
    }

    static var conservative: RetryConfig {
        RetryConfig(
            maxAttempts: 2,
            initialDelay: 0.25,
            backoffMultiplier: 3.0,
            shouldRetry: { $0.isRecoverable && $0.severity != .critical }
        )
    }
}

/// Coordinates the extraction pipeline: extraction → filtering
/// Eliminates direct coupling between OverlayWindow and extraction/filtering components
class ExtractionCoordinator {
    private let extractor: AccessibilityExtractor
    private let filterEngine: ElementFilterEngine
    private var observers: [WeakObserverBox] = []

    // Weak reference wrapper for observers
    private class WeakObserverBox {
        weak var observer: ExtractionProgressObserver?
        init(_ observer: ExtractionProgressObserver) {
            self.observer = observer
        }
    }

    init(extractor: AccessibilityExtractor, filterEngine: ElementFilterEngine) {
        self.extractor = extractor
        self.filterEngine = filterEngine
    }

    /// Register an observer for progress events
    func addObserver(_ observer: ExtractionProgressObserver) {
        observers.append(WeakObserverBox(observer))
    }

    /// Remove an observer
    func removeObserver(_ observer: ExtractionProgressObserver) {
        observers.removeAll { $0.observer === observer }
    }

    private func notifyObservers(_ event: ExtractionProgressEvent) {
        // Clean up nil references
        observers.removeAll { $0.observer == nil }
        // Notify all observers
        for box in observers {
            box.observer?.extractionProgress(event)
        }
    }

    /// Extract and filter elements for a target app
    func extractAndFilter(targetApp: NSRunningApplication?, timeout: TimeInterval = 5.0) async -> Result<FilteredExtractionResult, AccessibilityError> {
        let bundleID = targetApp?.bundleIdentifier
        let startTime = Date()

        // Notify: extraction started
        notifyObservers(.extractionStarted(targetApp: bundleID))

        // Extract elements
        let result = await extractor.extractElements(targetApp: targetApp, timeout: timeout)

        switch result {
        case .success(let (elements, context)):
            let duration = Date().timeIntervalSince(startTime)

            // Notify: extraction completed
            notifyObservers(.extractionCompleted(elementCount: elements.count, duration: duration))

            // Apply context-aware filtering
            let (filteredElements, startIndex) = filterEngine.filter(elements, context: context)

            // Notify: filtering completed
            notifyObservers(.filteringCompleted(originalCount: elements.count, filteredCount: filteredElements.count))

            debugLog("🔄 Extraction complete: \(elements.count) elements → \(filteredElements.count) after filtering")
            debugLog("   Context: bundle=\(context.bundleIdentifier ?? "nil"), url=\(context.url ?? "nil")")
            debugLog("   Shortcut start index: \(startIndex)")

            return .success(FilteredExtractionResult(
                elements: filteredElements,
                startIndex: startIndex,
                context: context,
                originalCount: elements.count
            ))

        case .failure(let error):
            // Notify: extraction failed
            notifyObservers(.extractionFailed(error: error))
            return .failure(error)
        }
    }

    /// Extract with automatic retry for recoverable errors
    func extractAndFilterWithRetry(
        targetApp: NSRunningApplication?,
        timeout: TimeInterval = 5.0,
        retryConfig: RetryConfig = .default
    ) async -> Result<FilteredExtractionResult, AccessibilityError> {
        var attempt = 0
        var delay = retryConfig.initialDelay

        while attempt < retryConfig.maxAttempts {
            attempt += 1

            let result = await extractAndFilter(targetApp: targetApp, timeout: timeout)

            switch result {
            case .success:
                if attempt > 1 {
                    debugLog("✅ Extraction succeeded after \(attempt) attempts")
                }
                return result

            case .failure(let error):
                let shouldRetry = retryConfig.shouldRetry(error) && attempt < retryConfig.maxAttempts

                if shouldRetry {
                    debugLog("⚠️ Extraction attempt \(attempt) failed: \(error.localizedDescription)")
                    debugLog("   Severity: \(error.severity), Recoverable: \(error.isRecoverable)")
                    debugLog("   Retrying in \(Int(delay * 1000))ms...")

                    // Notify observers about retry
                    notifyObservers(.extractionRetrying(attempt: attempt, error: error, delay: delay))

                    // Exponential backoff
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    delay *= retryConfig.backoffMultiplier
                } else {
                    if !error.isRecoverable {
                        debugLog("❌ Non-recoverable error, not retrying: \(error.localizedDescription)")
                    } else {
                        debugLog("❌ Max retry attempts (\(retryConfig.maxAttempts)) reached")
                    }
                    return result
                }
            }
        }

        // Should never reach here, but handle gracefully
        debugLog("⚠️ Retry loop exhausted, returning final attempt")
        return await extractAndFilter(targetApp: targetApp, timeout: timeout)
    }

    /// Extract with cascading fallback strategies for maximum reliability
    /// Tries progressively degraded extraction modes to ensure we get some data
    func extractAndFilterWithFallback(
        targetApp: NSRunningApplication?,
        retryConfig: RetryConfig = .default
    ) async -> Result<FilteredExtractionResult, AccessibilityError> {
        // Primary strategy: Full extraction with retry
        debugLog("🎯 Strategy 1: Full extraction with retry (timeout: 5s)")
        let primaryResult = await extractAndFilterWithRetry(
            targetApp: targetApp,
            timeout: 5.0,
            retryConfig: retryConfig
        )

        if case .success = primaryResult {
            debugLog("✅ Primary strategy succeeded")
            return primaryResult
        }

        // Fallback 1: Reduced timeout for faster response
        debugLog("🔄 Strategy 2 (Fallback): Reduced timeout extraction (2s)")
        let fastResult = await extractAndFilterWithRetry(
            targetApp: targetApp,
            timeout: 2.0,
            retryConfig: RetryConfig(
                maxAttempts: 2,
                initialDelay: 0.05,
                backoffMultiplier: 2.0,
                shouldRetry: { $0.isRecoverable }
            )
        )

        if case .success = fastResult {
            debugLog("✅ Fallback strategy 1 succeeded")
            return fastResult
        }

        // Fallback 2: Minimal extraction with very short timeout
        debugLog("🔄 Strategy 3 (Final Fallback): Minimal extraction (1s timeout, no retry)")
        let minimalResult = await extractAndFilter(
            targetApp: targetApp,
            timeout: 1.0
        )

        if case .success = minimalResult {
            debugLog("✅ Minimal extraction succeeded")
        } else {
            debugLog("❌ All extraction strategies failed")
        }

        return minimalResult
    }

    /// Invalidate extraction cache
    func invalidateCache() {
        extractor.invalidateCache()
    }
}

// MARK: - Accessibility Extractor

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

    // Element tree traversal
    private lazy var treeTraversal = ElementTreeTraversal(propertyExtractor: propertyExtractor, specialCaseHandlers: specialCaseHandlers)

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
        if let cached = accessibilityCache.getCachedElements(key: windowID) {
            print("Cache hit for window: \(windowID)")
            PerformanceProfiler.shared.end("5c_cache_lookup")

            // Create FilterContext for cached elements
            let filterContext = buildFilterContext(app: focusedApp, url: currentURL)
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

        // Extract from focused window if available, otherwise fall back to entire app
        // This prevents extracting elements from all windows (e.g., all browser tabs across all windows)
        let sourceElement = focusedWindowElement ?? appElement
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
        accessibilityCache.setCachedElements(key: windowID, elements: AccessibilityCache.CachedElements(elements: elements, timestamp: Date(), windowID: windowID))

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
        let filterContext = buildFilterContext(app: focusedApp, url: currentURL)

        return .success((elements: elements, context: filterContext))
    }

    private func deduplicateElements(_ elements: [UIElement]) -> [UIElement] {
        return deduplicator.deduplicate(elements)
    }

    /// Build filter context from app, URL, and optional window title
    private func buildFilterContext(app: NSRunningApplication, url: String?, windowTitle: String? = nil) -> FilterContext {
        return FilterContext(
            app: app,
            url: url,
            windowTitle: windowTitle
        )
    }

    /// Main recursive extraction method - delegates to ElementTreeTraversal
    private func extractElementsRecursive(from element: AXUIElement, windowFrame: CGRect?, timeout: TimeInterval, bundleIdentifier: String? = nil, depth: Int = 0, isInMainContent: Bool = false) async -> [UIElement] {
        return await treeTraversal.extractElementsRecursive(from: element, windowFrame: windowFrame, timeout: timeout, bundleIdentifier: bundleIdentifier, depth: depth, isInMainContent: isInMainContent)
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

// MARK: - Element Tree Traversal

/// Handles recursive traversal of accessibility element tree
/// Encapsulates all tree traversal logic, filtering, and special cases
class ElementTreeTraversal {
    private let propertyExtractor: ElementPropertyExtractor
    private let specialCaseHandlers: SpecialCaseHandlers

    init(propertyExtractor: ElementPropertyExtractor, specialCaseHandlers: SpecialCaseHandlers) {
        self.propertyExtractor = propertyExtractor
        self.specialCaseHandlers = specialCaseHandlers
    }

    /// Main recursive extraction method
    func extractElementsRecursive(from element: AXUIElement, windowFrame: CGRect?, timeout: TimeInterval, bundleIdentifier: String? = nil, depth: Int = 0, isInMainContent: Bool = false) async -> [UIElement] {
        let startTime = Date()
        var elements: [UIElement] = []

        // OPTIMIZATION: Limit recursion depth to avoid traversing entire tree
        let maxDepth = 20
        if depth > maxDepth {
            return []
        }

        // MEGA-BATCH OPTIMIZATION: Fetch ALL attributes in ONE IPC call
        let attrs = propertyExtractor.getAttributes(element: element, attributes: [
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
        let ignoredRoles = [
            "AXMenuBar", "AXMenu", "AXMenuItem", "AXMenuBarItem",
            "AXScrollBar", "AXSplitter", "AXToolbar"
        ]

        if ignoredRoles.contains(role) {
            debugLog("   ✂️ IGNORED: \(role) (semantic pruning)")
            return []
        }

        // GEOMETRIC PRUNING: Skip elements entirely outside the window frame
        if let windowFrame = windowFrame, role != "AXApplication" {
            if let position = attrs[kAXPositionAttribute],
               let size = attrs[kAXSizeAttribute] {
                var point = CGPoint.zero
                var rectSize = CGSize.zero
                AXValueGetValue(position as! AXValue, .cgPoint, &point)
                AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
                let elementFrame = CGRect(origin: point, size: rectSize)

                if !windowFrame.intersects(elementFrame) && elementFrame != .zero {
                    debugLog("   ✂️ PRUNED: \(role) off-screen at \(elementFrame) (window: \(windowFrame))")
                    return []
                }
            }
        }

        debugLog("🔎 Checking element: role=\(role), depth=\(depth), isInMainContent=\(isInMainContent)")

        // MAIN CONTENT DETECTION: When we encounter AXWebArea, mark all descendants as main content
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
            if let webElements = specialCaseHandlers.extractWebAreaElements(from: element) {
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

        // Check if element is clickable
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

        // Recursively get children
        if let children = attrs[kAXChildrenAttribute] as? [AXUIElement] {
            if children.count > 0 {
                debugLog("   → Element \(role) has \(children.count) children, recursing...")
                for (i, child) in children.enumerated() {
                    if let childRole = propertyExtractor.getAttribute(element: child, attribute: kAXRoleAttribute) as? String {
                        debugLog("      📋 Child \(i+1)/\(children.count): \(childRole)")
                    } else {
                        debugLog("      ⚠️ Child \(i+1)/\(children.count): NO ROLE!")
                    }
                }
            }

            // FINDER SPECIAL CASE: Handle AXRow elements specially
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
            if role != "AXStaticText" {
                debugLog("   → Element \(role) has no children")
            }
        }

        return elements
    }

    /// Handle Finder AXRow special case: only extract first AXCell (file name)
    private func handleFinderRow(_ children: [AXUIElement], elements: inout [UIElement], role: String, bundleIdentifier: String?, windowFrame: CGRect?, timeout: TimeInterval, startTime: Date, depth: Int, isInMainContent: Bool) async -> Bool {
        guard bundleIdentifier == Constants.finderBundleID && role == AXRole.row.rawValue else {
            return false
        }

        debugLog("   🗂️ FINDER ROW: Only extracting first cell (file name)")

        if let firstCell = children.first(where: { child in
            if let childRole = propertyExtractor.getAttribute(element: child, attribute: kAXRoleAttribute) as? String {
                return childRole == AXRole.cell.rawValue
            }
            return false
        }) {
            elements.append(contentsOf: await extractElementsRecursive(from: firstCell, windowFrame: windowFrame, timeout: timeout - Date().timeIntervalSince(startTime), bundleIdentifier: bundleIdentifier, depth: depth + 1, isInMainContent: isInMainContent))
        }

        return true
    }

    /// Try to extract a UI element from an AXUIElement if it meets inclusion criteria
    private func tryExtractElement(from element: AXUIElement, role: String, attrs: [String: AnyObject], bundleIdentifier: String?, isInMainContent: Bool) -> UIElement? {
        let subrole = propertyExtractor.getAttribute(element: element, attribute: kAXSubroleAttribute) as? String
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
            title = propertyExtractor.getAttribute(element: element, attribute: kAXDescriptionAttribute) as? String
        }
        if title == nil || title?.isEmpty == true {
            title = propertyExtractor.getAttribute(element: element, attribute: kAXHelpAttribute) as? String
        }

        // PRIORITY 2: Try to get title from children
        if (title == nil || title?.isEmpty == true), let children = attrs[kAXChildrenAttribute] as? [AXUIElement], !children.isEmpty {
            for child in children {
                if let childTitle = propertyExtractor.getAttribute(element: child, attribute: kAXTitleAttribute) as? String, !childTitle.isEmpty {
                    title = childTitle
                    debugLog("   📝 Got title from child: '\(childTitle)'")
                    break
                } else if let childValue = propertyExtractor.getAttribute(element: child, attribute: kAXValueAttribute) as? String, !childValue.isEmpty {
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

        // FILTER 4: Finder row containers should not be added
        let isFinderRowContainer = bundleIdentifier == Constants.finderBundleID &&
                                   (role == AXRole.row.rawValue || role == AXRole.outlineRow.rawValue)

        debugLog("📦 Element: '\(title ?? "NO TITLE")' (\(role)) - x:\(String(format: "%.1f", frame.origin.x)) y:\(String(format: "%.1f", frame.origin.y)) w:\(String(format: "%.1f", frame.width)) h:\(String(format: "%.1f", frame.height)) - \(meetsMinimumSize && !isFinderRowContainer ? "✅ INCLUDED" : "❌ FILTERED (\(isFinderRowContainer ? "Finder AXRow container" : "too small"))")")

        guard meetsMinimumSize && !isFinderRowContainer else {
            return nil
        }

        return UIElement(title: title!, role: role, frame: frame, axElement: element, isFromMainContent: isInMainContent)
    }
}

// MARK: - Error Types

/// Comprehensive error type system for Zaplr
enum AccessibilityError: Error {
    // Accessibility-specific errors
    case permissionDenied
    case noFocusedApp
    case extractionTimeout
    case invalidElement(reason: String)
    case attributeAccessFailed(attribute: String, element: String)

    // System errors
    case systemError(underlying: Error)
    case memoryPressure(availableMemory: UInt64)

    // Application errors
    case targetAppNotRunning(bundleID: String)
    case targetAppTerminated(bundleID: String)

    // Cache errors
    case cacheExpired
    case cacheCorrupted

    /// User-friendly error message
    var localizedDescription: String {
        switch self {
        case .permissionDenied:
            return "Accessibility permission denied. Please grant Zaplr permission in System Preferences > Privacy & Security > Accessibility."
        case .noFocusedApp:
            return "No focused application detected. Please activate an application window and try again."
        case .extractionTimeout:
            return "Element extraction timed out. The target application may be unresponsive."
        case .invalidElement(let reason):
            return "Invalid accessibility element: \(reason)"
        case .attributeAccessFailed(let attribute, let element):
            return "Failed to access '\(attribute)' attribute on element '\(element)'"
        case .systemError(let underlying):
            return "System error: \(underlying.localizedDescription)"
        case .memoryPressure(let available):
            return "Memory pressure detected. Available: \(available / 1_000_000)MB"
        case .targetAppNotRunning(let bundleID):
            return "Target application '\(bundleID)' is not running"
        case .targetAppTerminated(let bundleID):
            return "Target application '\(bundleID)' was terminated during extraction"
        case .cacheExpired:
            return "Cached data expired. Performing fresh extraction."
        case .cacheCorrupted:
            return "Cache data corrupted. Clearing cache and retrying."
        }
    }

    /// Recovery suggestion for the error
    var recoverySuggestion: String? {
        switch self {
        case .permissionDenied:
            return "Open System Preferences, navigate to Privacy & Security > Accessibility, and enable Zaplr."
        case .noFocusedApp:
            return "Click on an application window to focus it, then press the Zaplr hotkey again."
        case .extractionTimeout:
            return "Try closing heavy applications or restarting the target application."
        case .invalidElement:
            return "This is likely a temporary issue. Try rescanning with Cmd+R."
        case .attributeAccessFailed:
            return "The target application may not fully support accessibility features."
        case .systemError:
            return "Try restarting Zaplr. If the problem persists, restart your Mac."
        case .memoryPressure:
            return "Close unused applications to free up memory."
        case .targetAppNotRunning:
            return "Launch the target application and try again."
        case .targetAppTerminated:
            return "Relaunch the target application."
        case .cacheExpired, .cacheCorrupted:
            return nil // No action needed, automatic recovery
        }
    }

    /// Whether this error is recoverable
    var isRecoverable: Bool {
        switch self {
        case .permissionDenied, .systemError:
            return false
        case .noFocusedApp, .extractionTimeout, .invalidElement, .attributeAccessFailed,
             .memoryPressure, .targetAppNotRunning, .targetAppTerminated, .cacheExpired, .cacheCorrupted:
            return true
        }
    }

    /// Severity level for logging and monitoring
    var severity: ErrorSeverity {
        switch self {
        case .permissionDenied, .systemError:
            return .critical
        case .targetAppTerminated, .memoryPressure:
            return .high
        case .noFocusedApp, .extractionTimeout, .targetAppNotRunning:
            return .medium
        case .invalidElement, .attributeAccessFailed, .cacheExpired, .cacheCorrupted:
            return .low
        }
    }
}

/// Error severity levels
enum ErrorSeverity: Int, Comparable {
    case low = 0
    case medium = 1
    case high = 2
    case critical = 3

    static func < (lhs: ErrorSeverity, rhs: ErrorSeverity) -> Bool {
        return lhs.rawValue < rhs.rawValue
    }
}

// MARK: - Equatable Conformance

extension AccessibilityError: Equatable {
    static func == (lhs: AccessibilityError, rhs: AccessibilityError) -> Bool {
        switch (lhs, rhs) {
        // Simple cases without associated values
        case (.permissionDenied, .permissionDenied),
             (.noFocusedApp, .noFocusedApp),
             (.extractionTimeout, .extractionTimeout),
             (.cacheExpired, .cacheExpired),
             (.cacheCorrupted, .cacheCorrupted):
            return true

        // Cases with single String associated value
        case (.invalidElement(let lReason), .invalidElement(let rReason)):
            return lReason == rReason

        // Cases with two String associated values
        case (.attributeAccessFailed(let lAttr, let lElem), .attributeAccessFailed(let rAttr, let rElem)):
            return lAttr == rAttr && lElem == rElem

        // Cases with UInt64 associated value
        case (.memoryPressure(let lMem), .memoryPressure(let rMem)):
            return lMem == rMem

        // Cases with String bundleID associated value
        case (.targetAppNotRunning(let lID), .targetAppNotRunning(let rID)):
            return lID == rID
        case (.targetAppTerminated(let lID), .targetAppTerminated(let rID)):
            return lID == rID

        // System error cases - can't compare underlying Error types
        // Consider two systemErrors equal only if both exist (not comparing content)
        case (.systemError, .systemError):
            return false // Conservative: treat as unequal since we can't compare underlying errors

        // All other combinations are not equal
        default:
            return false
        }
    }
}
