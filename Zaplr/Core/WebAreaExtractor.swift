import ApplicationServices
import Foundation

enum Browsers {
    static let finder = "com.apple.finder"

    static let bundleIdentifiers: Set<String> = [
        "com.apple.Safari",
        "com.google.Chrome",
        "com.microsoft.edgemac",
        "org.mozilla.firefox",
        "com.brave.Browser",
        "com.vivaldi.Vivaldi",
        "company.thebrowser.Browser", // Arc
        "company.thebrowser.dia",
        "app.zen-browser.zen",
        "net.imput.helium",
        "com.operasoftware.Opera",
        "org.chromium.Chromium",
    ]

    static func contains(_ bundleIdentifier: String?) -> Bool {
        bundleIdentifier.map(bundleIdentifiers.contains) ?? false
    }

    /// The window's AXDocument (Safari, Chrome), else its address bar: an http(s) text field outside the page.
    static func currentURL(in window: AXUIElement) -> String? {
        if let document = AX.text(window, kAXDocumentAttribute) { return document }
        var visited = 0
        return addressBarURL(in: window, visited: &visited)
    }

    private static func addressBarURL(in element: AXUIElement, visited: inout Int) -> String? {
        let nodeBudget = 300
        for child in AX.children(element) {
            guard visited < nodeBudget else { return nil }
            visited += 1
            let role = AX.role(child)
            // The page itself can be huge and never holds the address bar.
            if role == "AXWebArea" { continue }
            if role == "AXTextField", let value = AX.string(child, kAXValueAttribute),
               value.hasPrefix("http://") || value.hasPrefix("https://") {
                return value
            }
            if let url = addressBarURL(in: child, visited: &visited) { return url }
        }
        return nil
    }
}

/// Web content: AX search predicates find standard controls, a bounded scan finds custom clickable divs.
enum WebAreaExtractor {
    private static let searchKeys = [
        "AXButtonSearchKey", "AXCheckBoxSearchKey", "AXControlSearchKey", "AXGraphicSearchKey",
        "AXLinkSearchKey", "AXRadioGroupSearchKey", "AXTextFieldSearchKey",
    ]

    static let interactiveRoles: Set<String> = [
        "AXButton", "AXLink", "AXTextField", "AXTextArea", "AXComboBox", "AXSearchField",
        "AXCheckBox", "AXRadioButton", "AXPopUpButton",
    ]

    static func extract(from webArea: AXUIElement, deadline: Date) -> [UIElement] {
        // The predicate query on a large page can legitimately outlast the app-wide AX timeout.
        AXUIElementSetMessagingTimeout(webArea, 5)
        // WebKit accepts all keys in one query; Chromium needs one query per key.
        var elements = elements(in: webArea, searchKey: searchKeys as CFArray)
        if elements.isEmpty {
            for key in searchKeys where !ElementExtractor.isOutOfTime(deadline) {
                elements += self.elements(in: webArea, searchKey: key as CFString)
            }
        }
        var visited = 0
        elements += pressableNodes(in: webArea, depth: 0, visited: &visited, deadline: deadline).compactMap(makeWithParentFallback)
        return removingOverlaps(elements)
    }

    private static func elements(in webArea: AXUIElement, searchKey: CFTypeRef) -> [UIElement] {
        let query: [String: Any] = [
            "AXSearchKey": searchKey,
            "AXDirection": "AXDirectionNext",
            "AXImmediateDescendantsOnly": false,
            "AXResultsLimit": -1,
            "AXVisibleOnly": true,
        ]
        var value: AnyObject?
        guard AXUIElementCopyParameterizedAttributeValue(webArea, "AXUIElementsForSearchPredicate" as CFString, query as CFTypeRef, &value) == .success,
              let nodes = value as? [AXUIElement] else { return [] }
        // Some browsers return plain text nodes; they are never targets.
        return nodes.filter { AX.role($0) != "AXStaticText" }.compactMap(makeWithParentFallback)
    }

    /// sr-only inputs (e.g. `<input type="file">` in a visible `<label>`) are too small: use the parent instead.
    private static func makeWithParentFallback(_ node: AXUIElement) -> UIElement? {
        ElementFactory.make(from: node) ?? AX.parent(node).flatMap { ElementFactory.make(from: $0) }
    }

    /// Clickable nodes the predicates miss: AXPress on a non-standard role, or a button-like DOM class.
    private static func pressableNodes(in element: AXUIElement, depth: Int, visited: inout Int, deadline: Date) -> [AXUIElement] {
        let nodeBudget = 500
        guard depth < 15, visited < nodeBudget else { return [] }
        var result: [AXUIElement] = []
        for child in AX.children(element) {
            guard visited < nodeBudget, !ElementExtractor.isOutOfTime(deadline) else { break }
            visited += 1
            let role = AX.role(child) ?? ""
            if interactiveRoles.contains(role) || role == "AXImage" || role == "AXStaticText" { continue }
            if AX.hasPressAction(child) || hasButtonClass(child) {
                result.append(child)
            } else {
                result += pressableNodes(in: child, depth: depth + 1, visited: &visited, deadline: deadline)
            }
        }
        return result
    }

    /// "anysphere-button", "btn-primary", "MuiButton-root"…
    private static func hasButtonClass(_ element: AXUIElement) -> Bool {
        let classes = AX.attribute(element, "AXDOMClassList") as? [String] ?? []
        return classes.contains { name in
            let lower = name.lowercased()
            return lower.contains("button") || lower.contains("-btn") || lower.hasPrefix("btn")
        }
    }

    /// Drops one of two elements overlapping >80% of the smaller, unless sizes differ >4× (nav link inside a banner).
    /// Keeps the interactive one, else the larger one.
    static func removingOverlaps(_ elements: [UIElement]) -> [UIElement] {
        func area(_ rect: CGRect) -> CGFloat { rect.width * rect.height }
        var removed = Set<Int>()
        for i in elements.indices where !removed.contains(i) {
            for j in elements.indices.dropFirst(i + 1) where !removed.contains(j) {
                let a = elements[i], b = elements[j]
                let overlap = a.frame.intersection(b.frame)
                guard !overlap.isNull else { continue }
                let smaller = min(area(a.frame), area(b.frame))
                let larger = max(area(a.frame), area(b.frame))
                guard smaller > 0, area(overlap) / smaller > 0.8, larger <= smaller * 4 else { continue }
                let aInteractive = interactiveRoles.contains(a.role)
                let loser = aInteractive != interactiveRoles.contains(b.role)
                    ? (aInteractive ? j : i)
                    : (area(a.frame) >= area(b.frame) ? j : i)
                removed.insert(loser)
                // A removed element must not remove others.
                if loser == i { break }
            }
        }
        return elements.indices.filter { !removed.contains($0) }.map { elements[$0] }
    }
}
