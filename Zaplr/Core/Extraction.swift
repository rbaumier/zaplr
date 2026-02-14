import Foundation
import ApplicationServices
import CoreGraphics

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
    /// Unified element extraction function
    /// - Parameters:
    ///   - axElement: The accessibility element to extract
    ///   - bundleIdentifier: Optional bundle ID for app-specific filtering (e.g., Finder)
    ///   - isFromMainContent: Whether element is from main content area
    ///   - preloadedAttrs: Optional pre-loaded attributes (for performance in tree traversal)
    /// - Returns: UIElement if extraction succeeds, nil if filtered out
    func createUIElement(
        from axElement: AXUIElement,
        bundleIdentifier: String? = nil,
        isFromMainContent: Bool = true,
        preloadedAttrs: [String: AnyObject]? = nil
    ) -> UIElement? {
        guard let role = getAttribute(element: axElement, attribute: kAXRoleAttribute) as? String else {
            return nil
        }

        let subrole = getAttribute(element: axElement, attribute: kAXSubroleAttribute) as? String

        // SECURITY: Skip password/secure text fields - never expose their values
        if subrole == "AXSecureTextField" {
            debugLog("   🔒 FILTERED: Secure text field (password)")
            return nil
        }

        // FILTER: Skip window control buttons
        let windowControlSubroles = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]
        if let subrole = subrole, windowControlSubroles.contains(subrole) {
            debugLog("   ✂️ FILTERED: Window control button (\(subrole))")
            return nil
        }

        // FILTER: Skip list marker elements (::marker pseudo-elements from HTML lists)
        if role == "AXListMarker" {
            debugLog("   ✂️ FILTERED: List marker element")
            return nil
        }

        // FILTER: Skip hidden elements
        if let attrs = preloadedAttrs, let hidden = attrs[kAXHiddenAttribute] as? Bool, hidden {
            debugLog("   ✂️ FILTERED: Hidden element")
            return nil
        }

        let isInputField = [AXRole.textField.rawValue, AXRole.textArea.rawValue, AXRole.searchField.rawValue].contains(role)

        var (title, foundAttribute, searchAliases) = resolveTitle(
            from: axElement, role: role, subrole: subrole,
            isInput: isInputField, preloadedAttrs: preloadedAttrs
        )

        // FILTER: Skip list marker characters (bullet points from ::marker pseudo-elements)
        if role == AXRole.staticText.rawValue {
            let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
            let listMarkerChars: Set<Character> = ["•", "◦", "▪", "▫", "▸", "▹", "‣", "⁃", "◾", "◽", "■", "□", "●", "○"]
            if trimmed.count == 1, let char = trimmed.first, listMarkerChars.contains(char) {
                debugLog("❌ Filtered [\(role)] '\(title)' - list marker bullet")
                return nil
            }
        }

        // Handle empty title cases
        if title.isEmpty {
            // Images/graphics without labels are not useful - skip them
            let skipWithoutText = ["AXImage", "AXGroup", "AXGenericElement"]
            if skipWithoutText.contains(role) || (subrole != nil && skipWithoutText.contains(subrole!)) {
                debugLog("❌ Filtered [\(role)] - image/graphic/group without title")
                return nil
            }

            let allowedWithoutText = [
                AXRole.link.rawValue,
                AXRole.button.rawValue,
                AXRole.textField.rawValue,
                AXRole.textArea.rawValue,
                AXRole.comboBox.rawValue,
                AXRole.searchField.rawValue
            ]

            if !allowedWithoutText.contains(role) {
                debugLog("❌ Filtered [\(role)] - no text found")
                return nil
            }

            // For input fields, try to use placeholder as title
            if isInputField {
                if let placeholder = getAttribute(element: axElement, attribute: "AXPlaceholderValue") as? String,
                   !placeholder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    title = placeholder.trimmingCharacters(in: .whitespacesAndNewlines)
                    foundAttribute = "placeholder-fallback"
                    debugLog("✅ Keeping [\(role)] - using placeholder as title: '\(title)'")
                } else {
                    title = role.replacingOccurrences(of: "AX", with: "")
                    foundAttribute = "role-fallback"
                    debugLog("✅ Keeping [\(role)] without text - using role as title: '\(title)'")
                }
            } else if let subrole = subrole {
                title = subrole.replacingOccurrences(of: "AX", with: "")
                foundAttribute = "subrole-fallback"
                debugLog("✅ Keeping [\(role)] without text - using subrole as title: '\(title)'")
            } else {
                title = role.replacingOccurrences(of: "AX", with: "")
                foundAttribute = "role-fallback"
                debugLog("✅ Keeping [\(role)] without text - using role as title: '\(title)'")
            }
        }

        // Extract position and size
        var point = CGPoint.zero
        var rectSize = CGSize.zero

        if let position = (preloadedAttrs?[kAXPositionAttribute]) ?? getAttribute(element: axElement, attribute: kAXPositionAttribute),
           let pos = AXSafeCast.toCGPoint(position) {
            point = pos
        }

        if let size = (preloadedAttrs?[kAXSizeAttribute]) ?? getAttribute(element: axElement, attribute: kAXSizeAttribute),
           let sz = AXSafeCast.toCGSize(size) {
            rectSize = sz
        }

        let frame = CGRect(origin: point, size: rectSize)

        // FILTER: Size check - minimum 5x5 pixels
        guard frame.width >= 5 && frame.height >= 5 else {
            debugLog("❌ Filtered [\(role)] '\(title)' - too small (\(frame.width)x\(frame.height))")
            return nil
        }

        // FILTER: Finder row containers should not be added
        if bundleIdentifier == Constants.finderBundleID &&
           (role == AXRole.row.rawValue || role == AXRole.outlineRow.rawValue) {
            debugLog("❌ Filtered [\(role)] - Finder row container")
            return nil
        }

        debugLog("📦 Element: '\(title)' (\(role)) - \(String(format: "%.0fx%.0f", frame.width, frame.height)) ✅")

        return UIElement(title: title, role: role, frame: frame, searchAliases: searchAliases, axElement: axElement, isFromMainContent: isFromMainContent)
    }

    /// Get a trimmed, non-empty string attribute from an AX element
    private func trimmedAttribute(from element: AXUIElement, attribute: String) -> String? {
        guard let value = getAttribute(element: element, attribute: attribute) as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Return the first non-empty attribute match from a priority-ordered list
    private func firstNonEmptyAttribute(
        from element: AXUIElement,
        priorities: [(key: String, label: String)]
    ) -> (title: String, attribute: String)? {
        for (key, label) in priorities {
            if let value = trimmedAttribute(from: element, attribute: key) {
                return (value, label)
            }
        }
        return nil
    }

    /// Resolve a displayable title for an AX element
    /// Input fields: label sibling → title → aria-label → placeholder (+ search aliases)
    /// Non-input: title → desc → help → value → children
    private func resolveTitle(
        from axElement: AXUIElement,
        role: String,
        subrole: String?,
        isInput: Bool,
        preloadedAttrs: [String: AnyObject]?
    ) -> (title: String, attribute: String, aliases: [String]) {
        var title = ""
        var foundAttribute = ""
        var searchAliases: [String] = []

        if isInput {
            // Priority: label sibling → title → aria-label → placeholder
            if let label = findLabelSibling(for: axElement), !label.isEmpty {
                (title, foundAttribute) = (label, "label-sibling")
            } else if let result = firstNonEmptyAttribute(from: axElement, priorities: [
                (kAXTitleAttribute, "title"),
                (kAXDescriptionAttribute, "aria-label"),
                ("AXPlaceholderValue", "placeholder")
            ]) {
                (title, foundAttribute) = result
            }

            // Search aliases: placeholder (if not used as title) + current value
            if foundAttribute != "placeholder",
               let placeholder = trimmedAttribute(from: axElement, attribute: "AXPlaceholderValue") {
                searchAliases.append(placeholder)
            }
            // SECURITY: Never read values from secure text fields
            if subrole != "AXSecureTextField",
               let value = trimmedAttribute(from: axElement, attribute: kAXValueAttribute) {
                searchAliases.append(value)
            }
        } else {
            let attrs: [(key: String, label: String)] = [
                (kAXTitleAttribute, "title"),
                (kAXDescriptionAttribute, "desc"),
                (kAXHelpAttribute, "help"),
                (kAXValueAttribute, "value")
            ]

            if let result = firstNonEmptyAttribute(from: axElement, priorities: attrs) {
                (title, foundAttribute) = result
            } else {
                // Fallback: search children (for icon links like HN upvote)
                let children = (preloadedAttrs?[kAXChildrenAttribute] as? [AXUIElement]) ??
                               (getAttribute(element: axElement, attribute: kAXChildrenAttribute) as? [AXUIElement])
                for child in children ?? [] {
                    if let result = firstNonEmptyAttribute(from: child, priorities: attrs) {
                        (title, foundAttribute) = (result.title, "child-\(result.attribute)")
                        break
                    }
                }
            }
        }

        if !title.isEmpty {
            debugLog("✅ Resolved '\(title)' via \(foundAttribute)")
        }

        return (title, foundAttribute, searchAliases)
    }

    /// Extract text from a static text or label element
    /// Returns trimmed text if element is AXStaticText/AXLabel with non-empty value
    private func textFromStaticTextElement(_ element: AXUIElement) -> String? {
        guard let role = getAttribute(element: element, attribute: kAXRoleAttribute) as? String,
              role == AXRole.staticText.rawValue || role == "AXLabel",
              let text = getAttribute(element: element, attribute: kAXValueAttribute) as? String,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Find a label sibling for an input element
    /// Searches parent's children for AXStaticText elements near the input
    private func findLabelSibling(for element: AXUIElement) -> String? {
        // Get parent element
        guard let parentValue = getAttribute(element: element, attribute: kAXParentAttribute),
              let parent = AXSafeCast.toAXElement(parentValue) else {
            debugLog("🔍 findLabelSibling: no parent found")
            return nil
        }

        // Get all children of the parent
        guard let siblings = getAttribute(element: parent, attribute: kAXChildrenAttribute) as? [AXUIElement] else {
            debugLog("🔍 findLabelSibling: no siblings found")
            return nil
        }

        debugLog("🔍 findLabelSibling: found \(siblings.count) siblings")

        // Find the index of our element by comparing hashes
        let elementHash = CFHash(element)
        var elementIndex: Int?
        for (index, sibling) in siblings.enumerated() {
            if CFHash(sibling) == elementHash {
                elementIndex = index
                break
            }
        }

        guard let index = elementIndex else {
            debugLog("🔍 findLabelSibling: element not found in siblings")
            return nil
        }

        debugLog("🔍 findLabelSibling: element at index \(index)")

        // Look for label in previous sibling (common pattern: <label>Text</label><input>)
        if index > 0 {
            let prevSibling = siblings[index - 1]
            if let role = getAttribute(element: prevSibling, attribute: kAXRoleAttribute) as? String {
                debugLog("🔍 findLabelSibling: prev sibling role = \(role)")

                // If prev sibling is AXStaticText, use its value directly
                if let text = textFromStaticTextElement(prevSibling) {
                    debugLog("🔍 findLabelSibling: prev sibling value = '\(text)'")
                    return text
                }

                // If prev sibling is a Group, search for AXStaticText inside it
                if role == AXRole.group.rawValue {
                    if let groupChildren = getAttribute(element: prevSibling, attribute: kAXChildrenAttribute) as? [AXUIElement] {
                        debugLog("🔍 findLabelSibling: prev sibling is group with \(groupChildren.count) children")
                        for groupChild in groupChildren {
                            if let text = textFromStaticTextElement(groupChild) {
                                debugLog("🔍 findLabelSibling: found label in group: '\(text)'")
                                return text
                            }
                        }
                    }
                }
            }
        }

        // Also check for AXStaticText children of the parent (label might be parent's first child)
        for (sibIndex, sibling) in siblings.enumerated() where CFHash(sibling) != elementHash {
            if let text = textFromStaticTextElement(sibling) {
                debugLog("🔍 findLabelSibling: sibling[\(sibIndex)] value = '\(text)'")
                return text
            }
        }

        debugLog("🔍 findLabelSibling: no label found")
        return nil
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
        debugLog("🌐 extractBrowserURL: Trying Strategy 1 (AXDocument on focused window)")
        if let focusedWindowValue = propertyExtractor.getAttribute(element: appElement, attribute: kAXFocusedWindowAttribute),
           let focusedWindow = AXSafeCast.toAXElement(focusedWindowValue) {
            debugLog("   ✅ Got focused window")
            if let document = propertyExtractor.getAttribute(element: focusedWindow, attribute: "AXDocument") as? String, !document.isEmpty {
                debugLog("   ✅ Got AXDocument: \(document)")
                return document
            } else {
                debugLog("   ❌ AXDocument attribute is empty or not found")
            }
        } else {
            debugLog("   ❌ No focused window")
        }

        // Strategy 2: Try getting URL from address bar
        debugLog("🌐 extractBrowserURL: Trying Strategy 2 (address bar)")
        if let windows = propertyExtractor.getAttribute(element: appElement, attribute: kAXWindowsAttribute) as? [AXUIElement],
           let firstWindow = windows.first {
            debugLog("   ✅ Got first window, searching for URL...")
            if let url = findURLInWindow(firstWindow) {
                debugLog("   ✅ Found URL in address bar: \(url)")
                return url
            } else {
                debugLog("   ❌ No URL found in address bar")
            }
        } else {
            debugLog("   ❌ No windows found")
        }

        debugLog("🌐 extractBrowserURL: All strategies failed, returning nil")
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
        let query: [String: Any] = [
            "AXDirection": "AXDirectionNext",
            "AXImmediateDescendantsOnly": false,
            "AXResultsLimit": -1,
            "AXVisibleOnly": true
        ]

        let searchKeys = [
            AXAttribute.buttonSearchKey.rawValue,
            AXAttribute.checkBoxSearchKey.rawValue,
            AXAttribute.controlSearchKey.rawValue,
            AXAttribute.graphicSearchKey.rawValue,
            AXAttribute.linkSearchKey.rawValue,
            AXAttribute.radioGroupSearchKey.rawValue,
            AXAttribute.textFieldSearchKey.rawValue
        ]

        var elements: [UIElement] = []

        // Try multi-key search first (WebKit style)
        var multiSearchQuery = query
        multiSearchQuery["AXSearchKey"] = searchKeys

        if let rawElements = propertyExtractor.getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: multiSearchQuery as CFTypeRef) as? [AXUIElement] {
            let filteredElements = rawElements.compactMap { propertyExtractor.createUIElement(from: $0) }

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
/// Provides TTL-based cache with automatic cleanup and generation tracking
class AccessibilityCache {
    // Generation counter - increments on each invalidation
    // Cached entries with older generation are considered stale
    private var cacheGeneration: UInt64 = 0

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
        let url: String?  // Store URL for cache validation
        let windowTitle: String?  // Store window title for cache validation
        let generation: UInt64  // Generation at cache time

        init(elements: [UIElement], timestamp: Date, windowID: String, url: String?, windowTitle: String?, generation: UInt64 = 0) {
            self.elements = elements
            self.timestamp = timestamp
            self.windowID = windowID
            self.url = url
            self.windowTitle = windowTitle
            self.generation = generation
        }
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

    /// Invalidate all cached elements by incrementing generation
    /// Existing cache entries will be rejected on next access
    func invalidateCache() {
        cacheGeneration += 1
        debugLog("Cache invalidated (generation now: \(cacheGeneration))")
        elementsCache.removeAll()
    }

    /// Get cached UI elements if valid (TTL and generation check)
    func getCachedElements(key: String) -> CachedElements? {
        guard let cached = elementsCache[key] else {
            return nil
        }

        // Check TTL
        guard Date().timeIntervalSince(cached.timestamp) < elementsCacheTimeout else {
            debugLog("🔄 Cache expired (TTL): \(key)")
            elementsCache.removeValue(forKey: key)
            return nil
        }

        // Check generation (cache was invalidated since this entry was stored)
        guard cached.generation == cacheGeneration else {
            debugLog("🔄 Cache stale (generation \(cached.generation) < \(cacheGeneration)): \(key)")
            elementsCache.removeValue(forKey: key)
            return nil
        }

        return cached
    }

    /// Current cache generation (for storing with new entries)
    var currentGeneration: UInt64 {
        return cacheGeneration
    }

    /// Store UI elements in cache with current generation
    func setCachedElements(key: String, elements: CachedElements) {
        // Store with current generation
        let entryWithGeneration = CachedElements(
            elements: elements.elements,
            timestamp: elements.timestamp,
            windowID: elements.windowID,
            url: elements.url,
            windowTitle: elements.windowTitle,
            generation: cacheGeneration
        )
        elementsCache[key] = entryWithGeneration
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
    func extractElementsRecursive(from element: AXUIElement, windowFrame: CGRect?, timeout: TimeInterval, bundleIdentifier: String? = nil, depth: Int = 0, isInMainContent: Bool = false, filterMode: FilterMode = .all) async -> [UIElement] {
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

        // FILTER MODE PRUNING: In input mode, skip non-input elements early
        if filterMode == .input {
            let inputRolesForFilter = [AXRole.textField.rawValue, AXRole.textArea.rawValue, AXRole.searchField.rawValue, AXRole.comboBox.rawValue]
            // DEBUG: Log all roles seen in input mode
            debugLog("   🔍 INPUT MODE: role=\(role), isInput=\(inputRolesForFilter.contains(role))")
            if !inputRolesForFilter.contains(role) {
                // Not an input - check if it might contain inputs (recurse through containers)
                let containerRoles = [
                    "AXGroup", "AXWindow", "AXWebArea", "AXApplication",
                    "AXScrollArea", "AXList", "AXTable"
                ]
                if !containerRoles.contains(role) {
                    // Not a container either - skip it entirely
                    debugLog("   ✂️ FILTERED: \(role) (input mode - not input or container)")
                    return []
                }
                // It's a container - continue recursion but don't extract this element
            }
        }

        // GEOMETRIC PRUNING: Skip elements entirely outside the window frame
        if let windowFrame = windowFrame, role != "AXApplication" {
            if let position = attrs[kAXPositionAttribute],
               let size = attrs[kAXSizeAttribute],
               let point = AXSafeCast.toCGPoint(position),
               let rectSize = AXSafeCast.toCGSize(size) {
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
            Logger.shared.log("🌐 Found AXWebArea, extracting web elements (main content)...")
            debugLog("📍 Using WebArea extraction path - marking all descendants as main content")
        }

        // Special handling for WebArea - use search predicates for web content
        if role == "AXWebArea" {
            if let webElements = specialCaseHandlers.extractWebAreaElements(from: element) {
                Logger.shared.log("✨ Extracted \(webElements.count) web elements")
                elements.append(contentsOf: webElements)
            } else {
                Logger.shared.log("⚠️ WebArea extraction returned nil")
            }
            return elements
        }

        // Check if element is clickable
        let clickableRoles = ["AXButton", "AXLink", "AXMenuItem", "AXPopUpButton",
                              "AXCheckBox", "AXRadioButton", "AXTextField", "AXTextArea",
                              "AXComboBox", "AXSearchField", "AXRow",
                              "AXTab", "AXRadioGroup", "AXCell"]

        // Try to extract element if it's a clickable role
        if clickableRoles.contains(role) {
            if let uiElement = propertyExtractor.createUIElement(from: element, bundleIdentifier: bundleIdentifier, isFromMainContent: currentIsInMainContent, preloadedAttrs: attrs) {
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
            if await handleFinderRow(children, elements: &elements, role: role, bundleIdentifier: bundleIdentifier, windowFrame: windowFrame, timeout: timeout, startTime: startTime, depth: depth, isInMainContent: currentIsInMainContent, filterMode: filterMode) {
                return elements
            }

            for (index, child) in children.enumerated() {
                if Date().timeIntervalSince(startTime) > timeout {
                    debugLog("   ⏱️ Timeout reached at depth \(depth)")
                    break
                }
                elements.append(contentsOf: await extractElementsRecursive(from: child, windowFrame: windowFrame, timeout: timeout - Date().timeIntervalSince(startTime), bundleIdentifier: bundleIdentifier, depth: depth + 1, isInMainContent: currentIsInMainContent, filterMode: filterMode))
            }
        } else {
            if role != "AXStaticText" {
                debugLog("   → Element \(role) has no children")
            }
        }

        return elements
    }

    /// Handle Finder AXRow special case: only extract first AXCell (file name)
    private func handleFinderRow(_ children: [AXUIElement], elements: inout [UIElement], role: String, bundleIdentifier: String?, windowFrame: CGRect?, timeout: TimeInterval, startTime: Date, depth: Int, isInMainContent: Bool, filterMode: FilterMode) async -> Bool {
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
            elements.append(contentsOf: await extractElementsRecursive(from: firstCell, windowFrame: windowFrame, timeout: timeout - Date().timeIntervalSince(startTime), bundleIdentifier: bundleIdentifier, depth: depth + 1, isInMainContent: isInMainContent, filterMode: filterMode))
        }

        return true
    }
}
