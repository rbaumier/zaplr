import AppKit
import ApplicationServices

enum AccessibilityError: Error, Equatable {
    case permissionDenied
    case noFocusedApp
    case notResponding

    var title: String {
        switch self {
        case .permissionDenied: "Accessibility Permission Required"
        case .noFocusedApp: "No Application Focused"
        case .notResponding: "Application Not Responding"
        }
    }

    var message: String {
        switch self {
        case .permissionDenied: "Accessibility permission denied. Please grant Zaplr permission in System Settings > Privacy & Security > Accessibility."
        case .noFocusedApp: "No focused application detected. Please activate an application window and try again."
        case .notResponding: "The application did not answer in time. Try again once it responds."
        }
    }
}

/// Walks the target window of an app and returns the elements the user can target.
/// Runs off the main thread (synchronous AX IPC for up to `timeout`); stops early when its task is cancelled.
nonisolated enum ElementExtractor {
    private static let maxDepth = 20
    private static let timeout: TimeInterval = 5
    /// Subtrees never walked. About the tree's structure, not what a target is (that is `ElementKind`).
    private static let prunedRoles: Set<String> = ["AXMenuBar", "AXMenu", "AXMenuItem", "AXMenuBarItem", "AXScrollBar", "AXSplitter", "AXToolbar"]
    /// The window's own buttons: never targets, and neither is the glyph inside them.
    private static let prunedSubroles: Set<String> = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]

    static func extract(from app: NSRunningApplication) -> Result<[UIElement], AccessibilityError> {
        #if DEBUG
        dispatchPrecondition(condition: .notOnQueue(.main))
        #endif
        guard AXIsProcessTrusted() else { return .failure(.permissionDenied) }

        let deadline = Date().addingTimeInterval(timeout)
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        let bundleID = app.bundleIdentifier
        // One window: extracting the whole app would include every browser window and tab.
        let window: AXUIElement?
        var elements: [UIElement]
        do {
            window = try respondingTargetWindow(of: appElement)
            elements = deduplicated(try traverse(window ?? appElement, visibleFrame: nil, siblings: nil, bundleID: bundleID, depth: 0, deadline: deadline))
        } catch {
            return .failure(.notResponding)
        }
        if let window, Browsers.contains(bundleID), !isOutOfTime(deadline),
           GoogleSearchFilter.applies(to: Browsers.currentURL(in: window, deadline: deadline)) {
            elements = GoogleSearchFilter.apply(elements, deadline: deadline)
        }
        debugLog("Extracted \(elements.count) elements from \(bundleID ?? "unknown")")
        return .success(elements)
    }

    /// The window Zaplr targets: the focused one, else the main one, else the first. Extraction and panel placement
    /// share this rule. Nil when the app has no window or does not answer.
    static func targetWindow(of appElement: AXUIElement) -> AXUIElement? {
        try? respondingTargetWindow(of: appElement)
    }

    private static func respondingTargetWindow(of appElement: AXUIElement) throws(AX.NotResponding) -> AXUIElement? {
        if let focused = try AX.respondingElement(appElement, kAXFocusedWindowAttribute) { return focused }
        if let main = try AX.respondingElement(appElement, kAXMainWindowAttribute) { return main }
        return try (AX.respondingAttribute(appElement, kAXWindowsAttribute) as? [AXUIElement])?.first
    }

    /// Zaplr's first AX message to an app costs up to ~100 ms more than the next ones (measured: Zed 75–119 ms, Safari
    /// 41–48 ms, then 0.1 ms). Sending one when the app activates keeps that cost off the hotkey's path.
    static func warmUp(_ pid: pid_t) {
        _ = targetWindow(of: AXUIElementCreateApplication(pid))
    }

    /// The walk is past its deadline, or its scan was superseded.
    static func isOutOfTime(_ deadline: Date) -> Bool {
        Task.isCancelled || Date() >= deadline
    }

    /// `visibleFrame`: the part of the window this subtree can show, narrowed by every enclosing scroll area (the root's
    /// own frame at depth 0). `siblings`: the parent's children, `element` included (nil at the root).
    /// Throws when the app does not answer the root read or a web area's queries; deeper silent nodes read as empty.
    private static func traverse(_ element: AXUIElement, visibleFrame: CGRect?, siblings: [AXUIElement]?, bundleID: String?, depth: Int, deadline: Date) throws(AX.NotResponding) -> [UIElement] {
        guard depth <= maxDepth else { return [] }
        let attributes = depth == 0
            ? try AX.respondingAttributes(element, ElementFactory.batchedAttributes)
            : AX.attributes(element, ElementFactory.batchedAttributes)
        guard let role = attributes[kAXRoleAttribute] as? String, !prunedRoles.contains(role) else { return [] }
        let subrole = attributes[kAXSubroleAttribute] as? String
        if let subrole, prunedSubroles.contains(subrole) { return [] }

        // Skip subtrees entirely outside the visible frame (empty frames are unknown, not off-screen).
        let frame = AX.frame(preloaded: attributes)
        // A window without a readable frame prunes nothing (an empty rect intersects no frame).
        let visibleFrame = depth == 0 && !frame.isEmpty ? frame : visibleFrame
        if let visibleFrame, !frame.isEmpty, !visibleFrame.intersects(frame) {
            return []
        }
        // Content scrolled out of a scroll area keeps its coordinates outside the area.
        let isClipping = !frame.isEmpty && (role == "AXScrollArea" || role == "AXWebArea")
        let childVisibleFrame = isClipping ? visibleFrame?.intersection(frame) ?? frame : visibleFrame

        // Web content (the page's main content): search predicates beat recursion there.
        if role == "AXWebArea" {
            return try WebAreaExtractor.extract(from: element, visibleFrame: childVisibleFrame, deadline: deadline)
        }

        let allChildren = attributes[kAXChildrenAttribute] as? [AXUIElement] ?? []
        var children = allChildren
        if role == "AXTable" || role == "AXOutline" {
            children = droppingHiddenRows(of: element, from: children)
        }
        // Finder rows are containers: only their first cell (the file name) is a target.
        if bundleID == Finder.bundleIdentifier, role == "AXRow" {
            guard let nameCell = children.first(where: { AX.role($0) == "AXCell" }) else { return [] }
            return try traverse(nameCell, visibleFrame: childVisibleFrame, siblings: allChildren, bundleID: bundleID, depth: depth + 1, deadline: deadline)
        }

        var elements: [UIElement] = []
        // The role alone decides here: reading settability on every node would cost one IPC each.
        let isControl = ElementKind(role: role, subrole: subrole, isValueSettable: false, isInEditableContent: false) != .other
        // Pressable leaves count too (e.g. Messages conversations are AXStaticText with AXPress).
        if isControl || (children.isEmpty && AX.hasPressAction(element)),
           case .success(let uiElement) = ElementFactory.make(from: element, attributes: attributes.merging(AX.attributes(element, ElementFactory.ownAttributes)) { $1 },
                                                              isWebContent: false, visibleFrame: visibleFrame, siblings: siblings, deadline: deadline) {
            elements.append(uiElement)
        }
        for child in children {
            guard !isOutOfTime(deadline) else { break }
            elements += try traverse(child, visibleFrame: childVisibleFrame, siblings: allChildren, bundleID: bundleID, depth: depth + 1, deadline: deadline)
        }
        return elements
    }

    /// A table lists every row among its children (thousands in a big Finder folder): keep only the visible ones,
    /// and the header and columns. Two reads instead of one per hidden row.
    private static func droppingHiddenRows(of table: AXUIElement, from children: [AXUIElement]) -> [AXUIElement] {
        guard let visibleRows = AX.attribute(table, kAXVisibleRowsAttribute) as? [AXUIElement],
              let rows = AX.attribute(table, kAXRowsAttribute) as? [AXUIElement],
              rows.count > visibleRows.count else { return children }
        let hiddenRows = Set(rows).subtracting(visibleRows)
        return children.filter { !hiddenRows.contains($0) }
    }

    /// Several AX nodes often describe the same visual element.
    private static func deduplicated(_ elements: [UIElement]) -> [UIElement] {
        var seen = Set<String>()
        return elements.filter { element in
            let f = element.frame
            let rounded = [f.minX, f.minY, f.width, f.height].map { ($0 * 10).rounded() / 10 }
            return seen.insert("\(element.title)|\(element.role)|\(rounded)").inserted
        }
    }
}

/// Bounds a descendant walk by node count and by the extraction deadline (which also ends a superseded scan).
nonisolated struct NodeBudget {
    private var nodesLeft: Int
    private let deadline: Date

    init(nodes: Int, deadline: Date) {
        nodesLeft = nodes
        self.deadline = deadline
    }

    /// Spends one node; false once the walk must stop.
    mutating func spend() -> Bool {
        guard nodesLeft > 0, !ElementExtractor.isOutOfTime(deadline) else { return false }
        nodesLeft -= 1
        return true
    }
}
