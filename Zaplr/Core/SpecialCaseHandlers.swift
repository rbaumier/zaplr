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

        return elements.isEmpty ? nil : deduplicateOverlapping(elements)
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
