import Foundation
import ApplicationServices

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
        guard let children = propertyExtractor.getAttribute(element: window, attribute: kAXChildrenAttribute) as? [AXUIElement] else {
            return nil
        }

        for child in children {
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
            let interactiveElements = filterInteractive(rawElements)
            elements = extractWithParentFallback(interactiveElements)

            debugLog("🔍 Multi-key: \(rawElements.count) raw -> \(elements.count) filtered")

            if !elements.isEmpty {
                appendPressableElements(to: &elements, in: webArea)
                return deduplicateOverlapping(elements)
            }
        }

        // Fallback: single-key searches (Chromium style)
        for searchKey in searchKeys {
            var singleSearchQuery = query
            singleSearchQuery["AXSearchKey"] = searchKey

            if let rawElements = propertyExtractor.getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: singleSearchQuery as CFTypeRef) as? [AXUIElement] {
                let interactiveElements = filterInteractive(rawElements)
                elements.append(contentsOf: extractWithParentFallback(interactiveElements))
            }
        }

        // Supplemental: find pressable elements missed by search predicates
        // (e.g., <div> with click handlers exposed as AXGroup with AXPress action)
        appendPressableElements(to: &elements, in: webArea)

        return elements.isEmpty ? nil : deduplicateOverlapping(elements)
    }

    /// Append pressable non-standard elements found via recursive traversal
    private func appendPressableElements(to elements: inout [UIElement], in webArea: AXUIElement) {
        var visited = 0
        let pressableRaw = findPressableWebElements(in: webArea, visited: &visited)
        if !pressableRaw.isEmpty {
            let pressableUIElements = extractWithParentFallback(pressableRaw)
            debugLog("🔍 Pressable scan: visited \(visited) nodes, found \(pressableUIElements.count) extra elements")
            elements.append(contentsOf: pressableUIElements)
        }
    }

    /// Recursively find clickable elements that search predicates miss:
    /// 1. Elements with AXPress action but non-standard roles (e.g., AXGroup with click handler)
    /// 2. Elements whose DOM classes suggest a button (e.g., "anysphere-button", "btn-primary")
    ///    even without AXPress — covers divs with no a11y markup
    private func findPressableWebElements(in element: AXUIElement, depth: Int = 0, visited: inout Int) -> [AXUIElement] {
        guard depth < 15, visited < 500 else { return [] }

        guard let children = propertyExtractor.getAttribute(element: element, attribute: kAXChildrenAttribute) as? [AXUIElement] else {
            return []
        }

        var result: [AXUIElement] = []

        for child in children {
            guard visited < 500 else { break }
            visited += 1

            let role = propertyExtractor.getAttribute(element: child, attribute: kAXRoleAttribute) as? String ?? ""

            // Skip roles already covered by search predicates
            if Self.interactiveRoles.contains(role) || role == AXRole.image.rawValue {
                continue
            }

            // Skip static text — never the target, most common in editor content
            if role == AXRole.staticText.rawValue {
                continue
            }

            // Check 1: AXPress action
            var actionNames: CFArray?
            let hasPress = AXUIElementCopyActionNames(child, &actionNames) == .success &&
                (actionNames as? [String])?.contains("AXPress") == true

            if hasPress {
                result.append(child)
                continue
            }

            // Check 2: DOM class names suggesting a button (for elements without a11y markup)
            if let domClasses = propertyExtractor.getAttribute(element: child, attribute: "AXDOMClassList") as? [String],
               domClasses.contains(where: { Self.isButtonClassName($0) }) {
                result.append(child)
                continue
            }

            // Recurse into non-pressable containers
            result.append(contentsOf: findPressableWebElements(in: child, depth: depth + 1, visited: &visited))
        }

        return result
    }

    /// Check if a CSS class name suggests an interactive button element
    private static func isButtonClassName(_ className: String) -> Bool {
        let lower = className.lowercased()
        // Match class names containing "button" or "btn" as a word boundary
        // e.g., "anysphere-button", "btn-primary", "MuiButton-root"
        // but NOT "button-group-container" type containers (those have children that are the real buttons)
        return lower.contains("button") || lower.contains("-btn") ||
               lower.hasPrefix("btn") || lower == "btn"
    }

    /// Filter out AXStaticText — non-interactive text nodes returned by some browsers' search predicates
    private func filterInteractive(_ rawElements: [AXUIElement]) -> [AXUIElement] {
        rawElements.filter { element in
            let role = propertyExtractor.getAttribute(element: element, attribute: kAXRoleAttribute) as? String
            return role != AXRole.staticText.rawValue
        }
    }

    /// Extract elements, falling back to parent for sr-only (tiny) elements
    /// e.g., <input type="file" class="sr-only"> inside a visible <label>
    private func extractWithParentFallback(_ rawElements: [AXUIElement]) -> [UIElement] {
        rawElements.compactMap { rawElement -> UIElement? in
            if let element = propertyExtractor.createUIElement(from: rawElement) {
                return element
            }
            // Element was filtered (likely too small / sr-only). Try parent's frame instead.
            if let parentValue = propertyExtractor.getAttribute(element: rawElement, attribute: kAXParentAttribute),
               let parent = AXSafeCast.toAXElement(parentValue) {
                return propertyExtractor.createUIElement(from: parent)
            }
            return nil
        }
    }

    private static let interactiveRoles: Set<String> = [
        AXRole.button.rawValue, AXRole.link.rawValue,
        AXRole.textField.rawValue, AXRole.textArea.rawValue,
        AXRole.comboBox.rawValue, AXRole.searchField.rawValue,
        AXRole.checkBox.rawValue, AXRole.radioButton.rawValue,
        AXRole.popUpButton.rawValue
    ]

    /// Remove elements whose frames overlap significantly (>80% of the smaller one).
    /// Prefers interactive elements (inputs, buttons, links) over containers.
    /// When both are interactive, keeps the larger one.
    private func deduplicateOverlapping(_ elements: [UIElement]) -> [UIElement] {
        var toRemove = Set<Int>()

        for i in 0..<elements.count {
            if toRemove.contains(i) { continue }
            for j in (i + 1)..<elements.count {
                if toRemove.contains(j) { continue }

                let intersection = elements[i].frame.intersection(elements[j].frame)
                guard !intersection.isNull else { continue }

                let overlapArea = intersection.width * intersection.height
                let smallerArea = min(
                    elements[i].frame.width * elements[i].frame.height,
                    elements[j].frame.width * elements[j].frame.height
                )

                guard smallerArea > 0, overlapArea / smallerArea > 0.8 else { continue }

                let largerArea = max(
                    elements[i].frame.width * elements[i].frame.height,
                    elements[j].frame.width * elements[j].frame.height
                )

                // Skip deduplication when elements have very different sizes —
                // a small nav link inside a large banner is a separate target, not a duplicate
                if largerArea > smallerArea * 4 {
                    continue
                }

                let iIsInteractive = Self.interactiveRoles.contains(elements[i].role)
                let jIsInteractive = Self.interactiveRoles.contains(elements[j].role)

                if iIsInteractive != jIsInteractive {
                    // Keep the interactive one, remove the container
                    toRemove.insert(iIsInteractive ? j : i)
                } else {
                    // Both same priority: keep the larger element
                    let areaI = elements[i].frame.width * elements[i].frame.height
                    let areaJ = elements[j].frame.width * elements[j].frame.height
                    toRemove.insert(areaI >= areaJ ? j : i)
                }
            }
        }

        return elements.enumerated()
            .filter { !toRemove.contains($0.offset) }
            .map { $0.element }
    }
}
