import Foundation
import ApplicationServices
import Combine
import AppKit

// MARK: - Configuration Constants

/// Configuration for text merging behavior
struct TextMergingConfig {
    /// Maximum vertical gap between text elements to consider them adjacent (in pixels)
    static let maxVerticalGap: CGFloat = 5.0
    /// Maximum horizontal offset between text elements to consider them aligned (in pixels)
    static let maxHorizontalOffset: CGFloat = 10.0
}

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
    func extractAndFilter(targetApp: NSRunningApplication?, timeout: TimeInterval = 5.0, filterMode: FilterMode = .all) async -> Result<FilteredExtractionResult, AccessibilityError> {
        let bundleID = targetApp?.bundleIdentifier
        let startTime = Date()

        // Notify: extraction started
        notifyObservers(.extractionStarted(targetApp: bundleID))

        // Extract elements with filter mode
        let result = await extractor.extractElements(targetApp: targetApp, timeout: timeout, filterMode: filterMode)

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
        retryConfig: RetryConfig = .default,
        filterMode: FilterMode = .all
    ) async -> Result<FilteredExtractionResult, AccessibilityError> {
        var attempt = 0
        var delay = retryConfig.initialDelay

        while attempt < retryConfig.maxAttempts {
            attempt += 1

            let result = await extractAndFilter(targetApp: targetApp, timeout: timeout, filterMode: filterMode)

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

    func extractElements(targetApp: NSRunningApplication? = nil, timeout: TimeInterval = 5.0, filterMode: FilterMode = .all) async -> Result<(elements: [UIElement], context: FilterContext), AccessibilityError> {
        guard checkAccessibilityPermission() else {
            EventLogger.shared.log(.extractionFailed(error: "Permission denied"))
            return .failure(.permissionDenied)
        }

        // Use provided target app, or fall back to frontmost app
        guard let focusedApp = targetApp ?? NSWorkspace.shared.frontmostApplication else {
            EventLogger.shared.log(.extractionFailed(error: "No focused app"))
            return .failure(.noFocusedApp)
        }

        let pid = focusedApp.processIdentifier
        let appElement = getCachedAppElement(pid: pid)

        // Get window title for unique cache key
        var windowTitle: String? = nil
        if let focusedWindowValue = getAttribute(element: appElement, attribute: kAXFocusedWindowAttribute) {
            if CFGetTypeID(focusedWindowValue as CFTypeRef) == AXUIElementGetTypeID() {
                let focusedWindow = focusedWindowValue as! AXUIElement
                windowTitle = getAttribute(element: focusedWindow, attribute: kAXTitleAttribute) as? String
            }
        }

        // Extract URL for browser apps (needed for URL-specific filtering)
        var currentURL: String? = nil
        if let bundleID = focusedApp.bundleIdentifier {
            if Constants.supportedBrowsers.contains(bundleID) {
                currentURL = extractBrowserURL(from: appElement)
                debugLog("🌐 Browser URL detected: \(currentURL ?? "unknown")")
                debugLog("🌐 URL extraction timestamp: \(Date().timeIntervalSince1970)")
            }
        }

        // Build unique cache key including window title and URL for browsers
        let windowID: String
        if let bundleID = focusedApp.bundleIdentifier, Constants.supportedBrowsers.contains(bundleID) {
            // For browsers: include URL in cache key to distinguish tabs
            let urlComponent = currentURL ?? "no-url"
            let titleComponent = windowTitle ?? "no-title"
            let urlHash = urlComponent.hashValue
            let titleHash = titleComponent.hashValue
            windowID = "\(pid)-\(bundleID)-\(urlHash)-\(titleHash)"
            debugLog("🔑 Browser cache key: pid=\(pid), url=\(urlComponent), title=\(titleComponent)")
            debugLog("🔑 Cache key components: urlHash=\(urlHash), titleHash=\(titleHash), fullKey=\(windowID)")
        } else {
            // For other apps: use window title if available
            let titleComponent = windowTitle ?? "no-title"
            windowID = "\(pid)-\(focusedApp.bundleIdentifier ?? "unknown")-\(titleComponent.hashValue)"
            debugLog("🔑 App cache key: pid=\(pid), bundle=\(focusedApp.bundleIdentifier ?? "unknown"), title=\(titleComponent)")
        }

        // Debug logging
        Logger.shared.log("📦 Extracting elements from: \(focusedApp.localizedName ?? "Unknown") (Bundle: \(focusedApp.bundleIdentifier ?? "unknown"), PID: \(pid))")

        // Enhanced logging: Track target app for investigation
        debugLog("🎯 Target app: \(focusedApp.bundleIdentifier ?? "unknown") (\(focusedApp.localizedName ?? "Unknown"))")

        // Log extraction start
        EventLogger.shared.log(.extractionStarted(targetApp: focusedApp.bundleIdentifier ?? "unknown"))

        // Check cache with validation
        debugLog("🔍 Checking cache for key: \(windowID)")
        if let cached = accessibilityCache.getCachedElements(key: windowID) {
            debugLog("📦 Found cached entry with \(cached.elements.count) elements, url=\(cached.url ?? "nil")")
            // Validate cache for browsers - URL must match
            if let bundleID = focusedApp.bundleIdentifier,
               Constants.supportedBrowsers.contains(bundleID) {
                // For browsers, BOTH cached and current URL must exist and match
                if let cachedURL = cached.url,
                   let current = currentURL,
                   cachedURL == current {
                    debugLog("✅ Cache hit (URL matches): \(windowID)")
                    debugLog("✅ Returning \(cached.elements.count) cached elements")
                    let filterContext = buildFilterContext(app: focusedApp, url: currentURL, windowTitle: windowTitle)
                    return .success((elements: cached.elements, context: filterContext))
                } else {
                    // Cache invalid: URL is nil or doesn't match
                    debugLog("🔄 Cache invalidated: URL mismatch or nil (cached=\(cached.url ?? "nil"), current=\(currentURL ?? "nil"))")
                    debugLog("🔄 Will perform fresh extraction")
                    // Continue with fresh extraction below
                }
            } else {
                // For non-browser apps, cache is valid if key matches
                debugLog("✅ Cache hit (non-browser): \(windowID)")
                debugLog("✅ Returning \(cached.elements.count) cached elements")
                let filterContext = buildFilterContext(app: focusedApp, url: currentURL, windowTitle: windowTitle)
                return .success((elements: cached.elements, context: filterContext))
            }
        } else {
            debugLog("📭 No cached entry found for this key")
        }

        debugLog("📭 Cache miss - extracting elements for window: \(windowID)")

        let extractStart = CFAbsoluteTimeGetCurrent()
        // Task 4: Use cached AXUIElement (already retrieved at line 324)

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

            Logger.shared.log("✅ Found focused window for PID \(pid) at \(windowFrame!)")
        } else {
            Logger.shared.log("⚠️ No focused window found for PID \(pid), extracting from entire app")
        }

        // Extract from focused window if available, otherwise fall back to entire app
        // This prevents extracting elements from all windows (e.g., all browser tabs across all windows)
        let sourceElement = focusedWindowElement ?? appElement

        // Check the role of the source element to see which path will be taken
        if let role = getAttribute(element: sourceElement, attribute: kAXRoleAttribute) as? String {
            if role == AXRole.webArea.rawValue {
                debugLog("📍 Source element is WebArea - will use WebArea extraction")
            } else {
                debugLog("📍 Source element is \(role) - will use recursive extraction")
            }
        }

        let recursiveStart = CFAbsoluteTimeGetCurrent()
        let rawElements = await extractElementsRecursive(from: sourceElement, windowFrame: windowFrame, timeout: timeout, bundleIdentifier: focusedApp.bundleIdentifier, filterMode: filterMode)
        let recursiveTime = (CFAbsoluteTimeGetCurrent() - recursiveStart) * 1000

        debugLog("🔍 Raw extraction: \(rawElements.count) elements from \(focusedApp.bundleIdentifier ?? "unknown")")
        debugLog("⏱️ Recursive extraction: \(String(format: "%.1f", recursiveTime))ms")
        if rawElements.isEmpty {
            debugLog("⚠️ No elements extracted - possible causes:")
            debugLog("   - App has no accessibility elements")
            debugLog("   - Timeout too short (\(timeout)s)")
            debugLog("   - Focused window not found")
            debugLog("   - WebArea extraction failed")
        }

        // Deduplicate elements with same title AND frame
        // Multiple AX elements can point to the same visual element
        let dedupeStart = CFAbsoluteTimeGetCurrent()
        let dedupedElements = deduplicateElements(rawElements)
        let dedupeTime = (CFAbsoluteTimeGetCurrent() - dedupeStart) * 1000
        debugLog("⏱️ Deduplication: \(String(format: "%.1f", dedupeTime))ms")

        // Merge consecutive static text elements
        let mergeStart = CFAbsoluteTimeGetCurrent()
        let elements = mergeConsecutiveTexts(dedupedElements)
        let mergeTime = (CFAbsoluteTimeGetCurrent() - mergeStart) * 1000
        debugLog("⏱️ Text merging: \(String(format: "%.1f", mergeTime))ms (\(dedupedElements.count) -> \(elements.count) elements)")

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
        accessibilityCache.setCachedElements(key: windowID, elements: AccessibilityCache.CachedElements(elements: elements, timestamp: Date(), windowID: windowID, url: currentURL, windowTitle: windowTitle))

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

    /// Merge consecutive static text elements that are visually adjacent
    ///
    /// This improves UX by treating paragraphs as single selectable elements rather than
    /// requiring separate selection of each line.
    ///
    /// - Parameter elements: Array of UIElements in extraction order
    /// - Returns: Array with adjacent text elements merged into compound elements
    private func mergeConsecutiveTexts(_ elements: [UIElement]) -> [UIElement] {
        var merged: [UIElement] = []
        var currentTextGroup: [UIElement] = []

        for element in elements {
            if element.isStaticText {
                // Check if this text is adjacent to previous text
                if let lastText = currentTextGroup.last {
                    let verticalDistance = abs(element.frame.minY - lastText.frame.maxY)
                    let horizontalAlignment = abs(element.frame.minX - lastText.frame.minX)

                    // Texts are considered adjacent based on configured thresholds
                    if verticalDistance < TextMergingConfig.maxVerticalGap &&
                       horizontalAlignment < TextMergingConfig.maxHorizontalOffset {
                        currentTextGroup.append(element)
                    } else {
                        // Not adjacent, flush current group
                        if !currentTextGroup.isEmpty {
                            merged.append(createMergedTextElement(from: currentTextGroup))
                            currentTextGroup = []
                        }
                        currentTextGroup = [element]
                    }
                } else {
                    currentTextGroup = [element]
                }
            } else {
                // Non-text element, flush any pending text group
                if !currentTextGroup.isEmpty {
                    merged.append(createMergedTextElement(from: currentTextGroup))
                    currentTextGroup = []
                }
                merged.append(element)
            }
        }

        // Flush final group
        if !currentTextGroup.isEmpty {
            merged.append(createMergedTextElement(from: currentTextGroup))
        }

        return merged
    }

    /// Create a single merged text element from a group of consecutive text elements
    private func createMergedTextElement(from texts: [UIElement]) -> UIElement {
        if texts.count == 1 {
            return texts[0]
        }

        // Combine frames using union
        let combinedFrame = texts.reduce(texts[0].frame) { result, text in
            result.union(text.frame)
        }

        // Combine titles with space separator
        let combinedTitle = texts.map { $0.title }.joined(separator: " ")

        // Create merged element using first element as base
        // Keep the first element's AXUIElement if available (for Swift-extracted elements)
        if let firstAXElement = texts[0].axElement {
            return UIElement(
                title: combinedTitle,
                role: AXRole.staticText.rawValue,
                frame: combinedFrame,
                axElement: firstAXElement,
                isFromMainContent: texts[0].isFromMainContent
            )
        } else {
            return UIElement(
                title: combinedTitle,
                role: AXRole.staticText.rawValue,
                frame: combinedFrame,
                isFromMainContent: texts[0].isFromMainContent
            )
        }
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
    private func extractElementsRecursive(from element: AXUIElement, windowFrame: CGRect?, timeout: TimeInterval, bundleIdentifier: String? = nil, depth: Int = 0, isInMainContent: Bool = false, filterMode: FilterMode = .all) async -> [UIElement] {
        return await treeTraversal.extractElementsRecursive(from: element, windowFrame: windowFrame, timeout: timeout, bundleIdentifier: bundleIdentifier, depth: depth, isInMainContent: isInMainContent, filterMode: filterMode)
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
