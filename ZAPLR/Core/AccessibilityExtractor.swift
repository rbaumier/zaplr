import Foundation
import ApplicationServices
import Combine
import AppKit

class AccessibilityExtractor {
    private var cache: [String: CachedElements] = [:]
    private let cacheTimeout: TimeInterval = 5.0
    private var workspaceObserver: NSObjectProtocol?

    struct CachedElements {
        let elements: [UIElement]
        let timestamp: Date
        let windowID: String
    }

    init() {
        setupWorkspaceObserver()
    }

    private func debugLog(_ message: String) {
        let logPath = "/tmp/zaplr-debug.log"
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        let logMessage = "[\(timestamp)] \(message)\n"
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
    }

    private func setupWorkspaceObserver() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.invalidateCache()
        }
    }

    func checkAccessibilityPermission() -> Bool {
        return AXIsProcessTrusted()
    }

    func extractElements(targetApp: NSRunningApplication? = nil, timeout: TimeInterval = 0.5) async -> Result<[UIElement], AccessibilityError> {
        guard checkAccessibilityPermission() else {
            return .failure(.permissionDenied)
        }

        // Use provided target app, or fall back to frontmost app
        guard let focusedApp = targetApp ?? NSWorkspace.shared.frontmostApplication else {
            return .failure(.noFocusedApp)
        }

        let pid = focusedApp.processIdentifier
        let windowID = "\(pid)-\(focusedApp.bundleIdentifier ?? "unknown")"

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

        // Check cache
        if let cached = cache[windowID],
           Date().timeIntervalSince(cached.timestamp) < cacheTimeout {
            print("Cache hit for window: \(windowID)")
            return .success(cached.elements)
        }

        print("Cache miss - extracting elements for window: \(windowID)")

        let appElement = AXUIElementCreateApplication(pid)

        // Get the focused window first, to only extract from it
        var focusedWindowElement: AXUIElement?
        var windowFrame: CGRect?
        if let focusedWindowValue = getAttribute(element: appElement, attribute: kAXFocusedWindowAttribute) {
            focusedWindowElement = (focusedWindowValue as! AXUIElement)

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

        // Extract from focused window if available, otherwise from entire app
        let sourceElement = focusedWindowElement ?? appElement

        // Check the role of the source element to see which path will be taken
        if let role = getAttribute(element: sourceElement, attribute: kAXRoleAttribute) as? String {
            if role == "AXWebArea" {
                debugLog("📍 Source element is WebArea - will use WebArea extraction")
            } else {
                debugLog("📍 Source element is \(role) - will use recursive extraction")
            }
        }

        let rawElements = await extractElementsRecursive(from: sourceElement, timeout: timeout)

        debugLog("🔍 Raw extraction: \(rawElements.count) elements from \(focusedApp.bundleIdentifier ?? "unknown")")
        if rawElements.isEmpty {
            debugLog("⚠️ No elements extracted - possible causes:")
            debugLog("   - App has no accessibility elements")
            debugLog("   - Timeout too short (\(timeout)s)")
            debugLog("   - Focused window not found")
            debugLog("   - WebArea extraction failed")
        }

        // Deduplicate elements with same title AND frame
        // Multiple AX elements can point to the same visual element
        let elements = deduplicateElements(rawElements)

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

        return .success(elements)
    }

    func extractIconElements(targetApp: NSRunningApplication?) async -> Result<[UIElement], AccessibilityError> {
        debugLog("🎨 Extracting icon elements (clickable without text)")

        // First extract all elements normally
        let allElementsResult = await extractElements(targetApp: targetApp)

        guard case .success(let allElements) = allElementsResult else {
            if case .failure(let error) = allElementsResult {
                return .failure(error)
            }
            return .failure(.extractionTimeout)
        }

        debugLog("   Total elements extracted: \(allElements.count)")

        // Filter for icons: clickable elements without visible text
        let iconElements = allElements.filter { element in
            // Icon = clickable element with no text or very short text (< 3 chars)
            let hasNoText = element.searchableText.isEmpty || element.searchableText.count < 3
            let isClickable = element.role.contains("Button") || element.role.contains("Link")

            return isClickable && hasNoText
        }

        debugLog("   Icon elements found: \(iconElements.count)")

        // Enrich icons with intelligent descriptions
        let enrichedIcons = iconElements.map { enrichIconWithDescription($0) }

        let iconsWithDescriptions = enrichedIcons.filter { !$0.title.isEmpty }.count
        let iconsGeneric = enrichedIcons.count - iconsWithDescriptions
        debugLog("   Icons with descriptions: \(iconsWithDescriptions), generic: \(iconsGeneric)")

        return .success(enrichedIcons)
    }

    private func enrichIconWithDescription(_ element: UIElement) -> UIElement {
        // If element already has a title/description, keep it
        if !element.title.isEmpty && element.title.count >= 3 {
            return element
        }

        // Try to get description from accessibility attributes
        if let label = getAttribute(element: element.axElement, attribute: kAXDescriptionAttribute) as? String,
           !label.isEmpty {
            return UIElement(title: label, role: element.role, frame: element.frame, axElement: element.axElement)
        }

        // Fallback: assign description based on element type and role
        let elementType = element.role.contains("Button") ? "Button" :
                         element.role.contains("Link") ? "Link" : "Icon"

        debugLog("   Enriched icon with generic description: '\(elementType)'")

        return UIElement(title: elementType, role: element.role, frame: element.frame, axElement: element.axElement)
    }

    private func deduplicateElements(_ elements: [UIElement]) -> [UIElement] {
        // Remove duplicates where multiple AX elements have the same title, role AND frame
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

    private func extractElementsRecursive(from element: AXUIElement, timeout: TimeInterval) async -> [UIElement] {
        let startTime = Date()
        var elements: [UIElement] = []

        // Get role
        guard let role = getAttribute(element: element, attribute: kAXRoleAttribute) as? String else {
            return []
        }

        // Log every element type we encounter (first 50 only to avoid spam)
        if elements.count < 50 {
            debugLog("🔎 Checking element: role=\(role)")
        }

        // Debug: log when we find a WebArea
        if role == "AXWebArea" {
            let logMessage = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] 🌐 Found AXWebArea, extracting web elements...\n"
            if let data = logMessage.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                    if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                        fileHandle.seekToEndOfFile()
                        fileHandle.write(data)
                        fileHandle.closeFile()
                    }
                }
            }
            debugLog("📍 Using WebArea extraction path")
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

        // Check if element is clickable
        let clickableRoles = ["AXButton", "AXLink", "AXMenuItem", "AXPopUpButton",
                              "AXCheckBox", "AXRadioButton", "AXTextField", "AXTextArea"]

        if clickableRoles.contains(role) {
            if let title = getAttribute(element: element, attribute: kAXTitleAttribute) as? String {
                var point = CGPoint.zero
                var rectSize = CGSize.zero

                if let position = getAttribute(element: element, attribute: kAXPositionAttribute) {
                    AXValueGetValue(position as! AXValue, .cgPoint, &point)
                }

                if let size = getAttribute(element: element, attribute: kAXSizeAttribute) {
                    AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
                }

                let frame = CGRect(origin: point, size: rectSize)

                // Only add elements that are visible (have non-zero size and non-empty title)
                if !title.isEmpty && frame.width > 0 && frame.height > 0 {
                    elements.append(UIElement(title: title, role: role, frame: frame, axElement: element))
                }
            }
        }

        // Check timeout
        if Date().timeIntervalSince(startTime) > timeout {
            return elements
        }

        // Recursively get children
        if let children = getAttribute(element: element, attribute: kAXChildrenAttribute) as? [AXUIElement] {
            for child in children {
                if Date().timeIntervalSince(startTime) > timeout {
                    break
                }
                elements.append(contentsOf: await extractElementsRecursive(from: child, timeout: timeout - Date().timeIntervalSince(startTime)))
            }
        }

        return elements
    }

    private func extractWebAreaElements(from webArea: AXUIElement) -> [UIElement]? {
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

        if let rawElements = getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: multiSearchQuery as CFTypeRef) as? [AXUIElement] {
            let filteredElements = rawElements.compactMap { createUIElement(from: $0) }

            // Debug log
            let debugMsg = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] 🔍 Multi-key: \(rawElements.count) raw -> \(filteredElements.count) filtered\n"
            if let data = debugMsg.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                    if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                        fileHandle.seekToEndOfFile()
                        fileHandle.write(data)
                        fileHandle.closeFile()
                    }
                }
            }

            elements = filteredElements
            if !elements.isEmpty {
                return elements
            }
        }

        // Fallback: single-key searches (Chromium style)
        for searchKey in searchKeys {
            var singleSearchQuery = query
            singleSearchQuery["AXSearchKey"] = searchKey

            if let rawElements = getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: singleSearchQuery as CFTypeRef) as? [AXUIElement] {
                elements.append(contentsOf: rawElements.compactMap { createUIElement(from: $0) })
            }
        }

        return elements.isEmpty ? nil : elements
    }

    private func createUIElement(from axElement: AXUIElement) -> UIElement? {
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
            let debugMsg = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] ❌ Filtered [\(role)] - no text found\n"
            if let data = debugMsg.data(using: .utf8) {
                if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
                    if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                        fileHandle.seekToEndOfFile()
                        fileHandle.write(data)
                        fileHandle.closeFile()
                    }
                }
            }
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

        return UIElement(title: title, role: role, frame: frame, axElement: axElement)
    }

    private func getParameterizedAttribute(element: AXUIElement, attribute: String, parameter: CFTypeRef) -> AnyObject? {
        var value: AnyObject?
        let result = AXUIElementCopyParameterizedAttributeValue(element, attribute as CFString, parameter, &value)
        return result == .success ? value : nil
    }

    private func getAttribute(element: AXUIElement, attribute: String) -> AnyObject? {
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return result == .success ? value : nil
    }

    func invalidateCache() {
        print("Cache invalidated")
        cache.removeAll()
    }

    deinit {
        if let observer = workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }
}

enum AccessibilityError: Error {
    case permissionDenied
    case noFocusedApp
    case extractionTimeout
}
