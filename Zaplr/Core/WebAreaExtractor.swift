import ApplicationServices
import Foundation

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
        var elements = elements(in: webArea, searchKey: searchKeys as CFArray, deadline: deadline)
        if elements.isEmpty {
            for key in searchKeys where !ElementExtractor.isOutOfTime(deadline) {
                elements += self.elements(in: webArea, searchKey: key as CFString, deadline: deadline)
            }
        }
        var visited = 0
        elements += targets(pressableNodes(in: webArea, depth: 0, visited: &visited, deadline: deadline), deadline: deadline)
        return removingOverlaps(elements)
    }

    private static func elements(in webArea: AXUIElement, searchKey: CFTypeRef, deadline: Date) -> [UIElement] {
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
        return targets(nodes, deadline: deadline)
    }

    /// Each node costs several AX calls and a page can return thousands: stop at the deadline.
    private static func targets(_ nodes: [AXUIElement], deadline: Date) -> [UIElement] {
        var targets: [UIElement] = []
        for node in nodes {
            guard !ElementExtractor.isOutOfTime(deadline) else { break }
            if let target = makeWithParentFallback(node) { targets.append(target) }
        }
        return targets
    }

    /// sr-only inputs (e.g. `<input type="file">` in a visible `<label>`) are too small: their parent stands in.
    /// Only for size: an excluded node (password field, hidden…) must not resurface as its parent.
    private static func makeWithParentFallback(_ node: AXUIElement) -> UIElement? {
        let attributes = AX.attributes(node, ElementFactory.batchedAttributes)
        // Some browsers return plain text nodes; they are never targets.
        guard attributes[kAXRoleAttribute] as? String != "AXStaticText" else { return nil }
        switch ElementFactory.make(from: node, attributes: attributes, isWebContent: true) {
        case .success(let element):
            return element
        case .failure(.excluded):
            return nil
        case .failure(.tooSmall):
            return AX.parent(node).flatMap { parent in
                try? ElementFactory.make(from: parent, attributes: AX.attributes(parent, ElementFactory.batchedAttributes), isWebContent: true).get()
            }
        }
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
