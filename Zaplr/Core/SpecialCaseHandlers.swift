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
            // Filter out AXStaticText — non-interactive text nodes returned by some browsers' search predicates
            let interactiveElements = rawElements.filter { element in
                let role = propertyExtractor.getAttribute(element: element, attribute: kAXRoleAttribute) as? String
                return role != AXRole.staticText.rawValue
            }
            let filteredElements = interactiveElements.compactMap { propertyExtractor.createUIElement(from: $0) }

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
                let interactiveElements = rawElements.filter { element in
                    let role = propertyExtractor.getAttribute(element: element, attribute: kAXRoleAttribute) as? String
                    return role != AXRole.staticText.rawValue
                }
                elements.append(contentsOf: interactiveElements.compactMap { propertyExtractor.createUIElement(from: $0) })
            }
        }

        return elements.isEmpty ? nil : elements
    }
}
