import AppKit
import ApplicationServices

/// Clicks or focuses a target element in another app.
enum ClickHandler {
    private static let edgePadding: CGFloat = 5
    /// AXPress is only reliable on menu items (e.g. web menus in Electron apps); other web elements report success without clicking.
    private static let reliablePressRoles: Set<String> = ["AXMenuItem"]
    /// Finder file-browser items (list, icon, column, gallery views); see `finderClickCount`.
    private static let finderItemRoles: Set<String> = ["AXCell", "AXRow", "AXImage", "AXGroup"]

    /// Returns false when nothing was done (the caller beeps). Call on the main thread: it waits for the target
    /// app to come to the front while still processing events.
    static func click(_ element: UIElement, type: ClickType, bundleIdentifier: String?, allElements: [UIElement]) -> Bool {
        guard let axElement = element.axElement else { return false }
        // AXPress on text fields does not reliably focus them; a field that refuses focus gets a click instead.
        if type == .normal, element.isTextInput, focusElementOrAncestor(axElement) { return true }
        if type == .normal, !element.isWebContent, reliablePressRoles.contains(element.role), press(axElement) { return true }

        var pid: pid_t = 0
        guard AXUIElementGetPid(axElement, &pid) == .success else { return false }
        waitUntilFrontmost(pid)
        // The element may have moved since extraction, or something else may now cover it (layout shift, a hostile
        // page or app): click where it is now, and only if the element under that point is the target.
        let point = clickPoint(for: element, at: AX.frame(axElement), among: allElements, isWebContent: element.isWebContent)
        guard elementAt(point, isPartOf: axElement, pid: pid) else { return type == .normal && press(axElement) }

        switch type {
        case .normal:
            let count = bundleIdentifier == Finder.bundleIdentifier
                ? finderClickCount(role: element.role, outlineIdentifier: nearestOutlineIdentifier(axElement)) : 1
            return postClick(at: point, button: .left, count: count)
        case .cmdClick: return postClick(at: point, button: .left, flags: .maskCommand)
        case .rightClick: return postClick(at: point, button: .right)
        }
    }

    /// `safeClickPoint` in `frame` (the target's current frame), except for wrapped web links: their bounding box's
    /// center may be plain text, so the top-right corner (on the link's first line) wins unless another element covers it.
    static func clickPoint(for target: UIElement, at frame: CGRect, among elements: [UIElement], isWebContent: Bool) -> CGPoint {
        let others = elements.filter { !$0.isSame(as: target) }.map(\.frame)
        if isWebContent, target.role == "AXLink", frame.height > 25 {
            let inset = max(edgePadding, frame.height * 0.25)
            let corner = CGPoint(x: frame.maxX - inset, y: frame.minY + inset)
            if !others.contains(where: { $0.contains(corner) }) { return corner }
        }
        return safeClickPoint(in: frame, avoiding: others)
    }

    /// Finder opens file items on double-click; everything else takes one click. This rule has flipped three times
    /// (U3): double-click only file-browser items (cells, rows, images, groups of the list, icon, column and gallery
    /// views), never controls (buttons, checkboxes, text fields, popups…, which would fire twice) and never sidebar
    /// items. The sidebar is an AXOutline whose identifier is not the list view's "ListView".
    /// `outlineIdentifier`: the nearest AXOutline ancestor's identifier ("" without one), nil without such an ancestor.
    static func finderClickCount(role: String, outlineIdentifier: String?) -> Int {
        let isSidebarItem = outlineIdentifier.map { $0 != "ListView" } ?? false
        return finderItemRoles.contains(role) && !isSidebarItem ? 2 : 1
    }

    private static func nearestOutlineIdentifier(_ element: AXUIElement) -> String? {
        var ancestor = AX.parent(element)
        for _ in 0..<3 {
            guard let current = ancestor else { return nil }
            if AX.role(current) == "AXOutline" { return AX.string(current, "AXIdentifier") ?? "" }
            ancestor = AX.parent(current)
        }
        return nil
    }

    /// The overlay only requests the target's activation; a click reaching a still-inactive window may only activate it.
    private static func waitUntilFrontmost(_ pid: pid_t) {
        let deadline = Date(timeIntervalSinceNow: 0.25)
        while NSWorkspace.shared.frontmostApplication?.processIdentifier != pid, Date() < deadline {
            RunLoop.current.run(mode: .default, before: min(deadline, Date(timeIntervalSinceNow: 0.01)))
        }
    }

    /// The topmost element at `point` (any app) belongs to `pid` and is the target, a descendant, or a close ancestor
    /// (some apps hit-test to the container of a leaf).
    private static func elementAt(_ point: CGPoint, isPartOf target: AXUIElement, pid: pid_t) -> Bool {
        var hit: AXUIElement?
        var hitPid: pid_t = 0
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &hit) == .success,
              let hit, AXUIElementGetPid(hit, &hitPid) == .success, hitPid == pid else { return false }
        return isAncestor(target, of: hit, maxLevels: 10) || isAncestor(hit, of: target, maxLevels: 2)
    }

    /// `ancestor` is `element` or one of its first `maxLevels` ancestors.
    private static func isAncestor(_ ancestor: AXUIElement, of element: AXUIElement, maxLevels: Int) -> Bool {
        var current: AXUIElement? = element
        for _ in 0...maxLevels {
            guard let node = current else { return false }
            if CFEqual(node, ancestor) { return true }
            current = AX.parent(node)
        }
        return false
    }

    private static func press(_ element: AXUIElement) -> Bool {
        AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
    }

    /// Gives keyboard focus to the element, or to its nearest focusable ancestor, off the main thread:
    /// a hung target would block each AX call for the messaging timeout.
    static func focus(_ element: UIElement) {
        guard let axElement = element.axElement else { return }
        Task.detached(priority: .userInitiated) { _ = focusElementOrAncestor(axElement) }
    }

    /// Whether the element, or its nearest focusable ancestor, took keyboard focus.
    private static func focusElementOrAncestor(_ element: AXUIElement) -> Bool {
        if setFocus(element) { return true }
        return ancestorWithSettableFocus(of: element).map(setFocus) ?? false
    }

    private static func setFocus(_ element: AXUIElement) -> Bool {
        AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success
            || AXUIElementPerformAction(element, "AXFocus" as CFString) == .success
    }

    private static func ancestorWithSettableFocus(of element: AXUIElement) -> AXUIElement? {
        var current = element
        for _ in 0..<10 {
            guard let parent = AX.parent(current) else { return nil }
            if AX.isSettable(parent, kAXFocusedAttribute) { return parent }
            current = parent
        }
        return nil
    }

    /// Center, unless another frame covers it: then the first in-frame edge point no other frame covers.
    private static func safeClickPoint(in frame: CGRect, avoiding others: [CGRect]) -> CGPoint {
        let center = CGPoint(x: frame.midX, y: frame.midY)
        let overlaps = others.filter(frame.intersects)
        guard !overlaps.isEmpty else { return center }

        let p = edgePadding
        let candidates = [
            CGPoint(x: frame.minX + p, y: frame.midY),
            CGPoint(x: frame.minX + p, y: frame.minY + p),
            CGPoint(x: frame.minX + p, y: frame.maxY - p),
            CGPoint(x: frame.midX, y: frame.minY + p),
            CGPoint(x: frame.maxX - p, y: frame.midY),
            CGPoint(x: frame.midX, y: frame.maxY - p),
        ]
        return candidates.first { point in frame.contains(point) && !overlaps.contains { $0.contains(point) } } ?? center
    }

    private static func postClick(at point: CGPoint, button: CGMouseButton, flags: CGEventFlags = [], count: Int = 1) -> Bool {
        let (down, up): (CGEventType, CGEventType) = button == .right ? (.rightMouseDown, .rightMouseUp) : (.leftMouseDown, .leftMouseUp)
        guard let event = CGEvent(mouseEventSource: nil, mouseType: down, mouseCursorPosition: point, mouseButton: button) else {
            debugLog("Failed to create mouse event")
            return false
        }
        event.flags = flags
        for clickState in 1...count {
            event.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
            event.type = down
            event.post(tap: .cgSessionEventTap)
            event.type = up
            event.post(tap: .cgSessionEventTap)
        }
        return true
    }
}
