import ApplicationServices
import Foundation

/// Web content: AX search predicates find standard controls, a bounded scan finds custom clickable divs.
nonisolated enum WebAreaExtractor {
    private static let searchKeys = [
        "AXButtonSearchKey", "AXCheckBoxSearchKey", "AXControlSearchKey", "AXGraphicSearchKey",
        "AXLinkSearchKey", "AXRadioGroupSearchKey", "AXTextFieldSearchKey",
    ]
    private static let pressableScanAttributes = [kAXRoleAttribute, kAXPositionAttribute, kAXSizeAttribute, kAXChildrenAttribute]

    /// Roles the predicate queries already return: the pressable scan skips them (and the images and texts inside
    /// controls). About the queries, not what a target is (that is `ElementKind`).
    private static let predicateRoles: Set<String> = [
        "AXButton", "AXLink", "AXTextField", "AXTextArea", "AXComboBox", "AXSearchField",
        "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXImage", "AXStaticText",
    ]

    /// `visibleFrame`: the web area's on-screen part; elements scrolled out of it are dropped.
    /// Throws when the page did not answer its first query and no query found anything.
    static func extract(from webArea: AXUIElement, visibleFrame: CGRect?, deadline: Date) throws(AX.NotResponding) -> [UIElement] {
        // WebKit accepts all keys in one query; Chromium needs one query per key.
        let allKeys = elements(in: webArea, searchKey: searchKeys as CFArray, visibleFrame: visibleFrame, deadline: deadline)
        var elements = allKeys ?? []
        if elements.isEmpty {
            for key in searchKeys {
                elements += self.elements(in: webArea, searchKey: key as CFString, visibleFrame: visibleFrame, deadline: deadline) ?? []
            }
        }
        // A timed-out first query used up the time the others needed: an empty page would hide a busy one.
        if allKeys == nil, elements.isEmpty { throw AX.NotResponding() }
        guard limitTimeout(of: webArea, to: deadline) else { return removingOverlaps(elements) }
        var budget = NodeBudget(nodes: 500, deadline: deadline)
        let pressable = pressableNodes(in: AX.children(webArea), visibleFrame: visibleFrame, depth: 0, budget: &budget)
        elements += targets(pressable, visibleFrame: visibleFrame, deadline: deadline)
        return removingOverlaps(elements)
    }

    /// The predicate query on a large page can outlast the app-wide AX timeout, but must not outlast the extraction.
    /// False when no time is left.
    private static func limitTimeout(of webArea: AXUIElement, to deadline: Date) -> Bool {
        guard !ElementExtractor.isOutOfTime(deadline) else { return false }
        AXUIElementSetMessagingTimeout(webArea, Float(min(5, deadline.timeIntervalSinceNow)))
        return true
    }

    /// Nil when the page did not answer the query in time.
    private static func elements(in webArea: AXUIElement, searchKey: CFTypeRef, visibleFrame: CGRect?, deadline: Date) -> [UIElement]? {
        guard limitTimeout(of: webArea, to: deadline) else { return [] }
        let query: [String: Any] = [
            "AXSearchKey": searchKey,
            "AXDirection": "AXDirectionNext",
            "AXImmediateDescendantsOnly": false,
            "AXResultsLimit": -1,
            "AXVisibleOnly": true,
        ]
        var value: AnyObject?
        let status = AXUIElementCopyParameterizedAttributeValue(webArea, "AXUIElementsForSearchPredicate" as CFString, query as CFTypeRef, &value)
        if status == .cannotComplete { return nil }
        guard status == .success, let nodes = value as? [AXUIElement] else { return [] }
        return targets(nodes, visibleFrame: visibleFrame, deadline: deadline)
    }

    /// Each node costs several AX calls and a page can return thousands: stop at the deadline.
    private static func targets(_ nodes: [AXUIElement], visibleFrame: CGRect?, deadline: Date) -> [UIElement] {
        var targets: [UIElement] = []
        for node in nodes {
            guard !ElementExtractor.isOutOfTime(deadline) else { break }
            if let target = makeWithParentFallback(node, visibleFrame: visibleFrame, deadline: deadline) {
                targets.append(target)
            }
        }
        return targets
    }

    /// sr-only inputs (e.g. `<input type="file">` in a visible `<label>`) are too small: their parent stands in.
    /// Only for size: an excluded node (password field, hidden…) must not resurface as its parent.
    private static func makeWithParentFallback(_ node: AXUIElement, visibleFrame: CGRect?, deadline: Date) -> UIElement? {
        let attributes = AX.attributes(node, ElementFactory.batchedAttributes)
        // Some browsers return plain text nodes; they are never targets.
        guard attributes[kAXRoleAttribute] as? String != "AXStaticText" else { return nil }
        switch ElementFactory.make(from: node, attributes: attributes, isWebContent: true, visibleFrame: visibleFrame, deadline: deadline) {
        case .success(let element):
            return element
        case .failure(.excluded), .failure(.outOfTime):
            return nil
        case .failure(.tooSmall):
            // Each read checks the deadline first, like `ElementFactory.make`: a hung page costs one timeout past it.
            guard !ElementExtractor.isOutOfTime(deadline), let parent = AX.parent(node),
                  !ElementExtractor.isOutOfTime(deadline) else { return nil }
            let attributes = AX.attributes(parent, ElementFactory.batchedAttributes)
            return try? ElementFactory.make(from: parent, attributes: attributes, isWebContent: true, visibleFrame: visibleFrame, deadline: deadline).get()
        }
    }

    /// Clickable nodes the predicates miss: AXPress on a non-standard role, or a button-like DOM class.
    /// Subtrees outside `visibleFrame` are skipped (empty frames are unknown, not off-screen).
    private static func pressableNodes(in nodes: [AXUIElement], visibleFrame: CGRect?, depth: Int, budget: inout NodeBudget) -> [AXUIElement] {
        guard depth < 15 else { return [] }
        var result: [AXUIElement] = []
        for node in nodes {
            guard budget.spend() else { break }
            let attributes = AX.attributes(node, pressableScanAttributes)
            let role = attributes[kAXRoleAttribute] as? String ?? ""
            if predicateRoles.contains(role) { continue }
            let frame = AX.frame(preloaded: attributes)
            if let visibleFrame, !frame.isEmpty, !visibleFrame.intersects(frame) { continue }
            if AX.hasPressAction(node) || hasButtonClass(node) {
                result.append(node)
            } else {
                let children = attributes[kAXChildrenAttribute] as? [AXUIElement] ?? []
                result += pressableNodes(in: children, visibleFrame: visibleFrame, depth: depth + 1, budget: &budget)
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
    /// Keeps the interactive one (any kind but `.other`), else the larger one. Order matters: earlier elements decide first, and a
    /// removed element no longer removes others.
    static func removingOverlaps(_ elements: [UIElement]) -> [UIElement] {
        let frames = elements.map(\.frame)
        // rivals[i]: the later elements (ascending) that i competes with. A top-to-bottom sweep only pairs
        // frames whose vertical ranges overlap, instead of comparing every pair.
        var rivals = Array(repeating: [Int](), count: frames.count)
        var open: [Int] = []
        for i in frames.indices.sorted(by: { frames[$0].minY < frames[$1].minY }) {
            open.removeAll { frames[$0].maxY <= frames[i].minY }
            for j in open where competes(frames[i], frames[j]) {
                rivals[min(i, j)].append(max(i, j))
            }
            open.append(i)
        }

        var removed = Array(repeating: false, count: frames.count)
        for i in frames.indices where !removed[i] {
            for j in rivals[i].sorted() where !removed[j] {
                let iInteractive = elements[i].kind != .other
                let loser = iInteractive != (elements[j].kind != .other)
                    ? (iInteractive ? j : i)
                    : (area(frames[i]) >= area(frames[j]) ? j : i)
                removed[loser] = true
                if loser == i { break }
            }
        }
        return elements.indices.filter { !removed[$0] }.map { elements[$0] }
    }

    private static func competes(_ a: CGRect, _ b: CGRect) -> Bool {
        let overlap = a.intersection(b)
        guard !overlap.isNull else { return false }
        let smaller = min(area(a), area(b))
        let larger = max(area(a), area(b))
        return smaller > 0 && area(overlap) / smaller > 0.8 && larger <= smaller * 4
    }

    private static func area(_ rect: CGRect) -> CGFloat { rect.width * rect.height }
}
