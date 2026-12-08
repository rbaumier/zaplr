import AppKit
import ApplicationServices

/// Clicks or focuses a target element in another app. The target app must already be active.
enum ClickHandler {
    private static let edgePadding: CGFloat = 5
    /// AXPress is only reliable on menu items (e.g. web menus in Electron apps); other web elements report success without clicking.
    private static let reliablePressRoles: Set<String> = ["AXMenuItem"]

    /// Returns false when no click could be posted (the mouse event cannot be created without the Accessibility permission).
    static func click(_ element: UIElement, type: ClickType, bundleIdentifier: String?, allElements: [UIElement]) -> Bool {
        // AXPress on text fields does not reliably focus them.
        if type == .normal, element.isTextInput {
            focus(element)
            return true
        }
        let isBrowser = Browsers.contains(bundleIdentifier)
        if type == .normal, !isBrowser, reliablePressRoles.contains(element.role), let axElement = element.axElement,
           AXUIElementPerformAction(axElement, kAXPressAction as CFString) == .success {
            return true
        }

        let point = clickPoint(for: element, among: allElements, isBrowser: isBrowser)
        let clickCount = bundleIdentifier == Finder.bundleIdentifier && !isFinderSidebarItem(element) ? 2 : 1
        switch type {
        case .normal: return postClick(at: point, button: .left, count: clickCount)
        case .cmdClick: return postClick(at: point, button: .left, flags: .maskCommand)
        case .rightClick: return postClick(at: point, button: .right)
        }
    }

    /// `safeClickPoint`, except for wrapped browser links: their bounding box's center may be plain text, so the
    /// top-right corner (on the link's first line) wins unless another element covers it.
    static func clickPoint(for target: UIElement, among elements: [UIElement], isBrowser: Bool) -> CGPoint {
        let frame = target.frame
        if isBrowser, target.role == "AXLink", frame.height > 25 {
            let inset = max(edgePadding, frame.height * 0.25)
            let corner = CGPoint(x: frame.maxX - inset, y: frame.minY + inset)
            if !elements.contains(where: { !$0.isSame(as: target) && $0.frame.contains(corner) }) { return corner }
        }
        return safeClickPoint(for: target, among: elements)
    }

    /// Finder opens items on double-click (list, icon, column views). Its sidebar is an outline without
    /// the file list's "ListView" identifier; its items take a single click.
    private static func isFinderSidebarItem(_ element: UIElement) -> Bool {
        guard let axElement = element.axElement else { return false }
        var ancestor = AX.parent(axElement)
        for _ in 0..<3 {
            guard let current = ancestor else { return false }
            if AX.role(current) == "AXOutline" { return AX.string(current, "AXIdentifier") != "ListView" }
            ancestor = AX.parent(current)
        }
        return false
    }

    /// Gives keyboard focus to the element, or to its nearest focusable ancestor.
    static func focus(_ element: UIElement) {
        guard let axElement = element.axElement else { return }
        if !setFocus(axElement), let ancestor = ancestorWithSettableFocus(of: axElement) {
            _ = setFocus(ancestor)
        }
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

    /// Center, unless another element covers it: then the first edge point not covered by any overlapping element.
    private static func safeClickPoint(for target: UIElement, among elements: [UIElement]) -> CGPoint {
        let frame = target.frame
        let center = CGPoint(x: frame.midX, y: frame.midY)
        let overlaps = elements.filter { !$0.isSame(as: target) && frame.intersects($0.frame) }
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
        return candidates.first { point in frame.contains(point) && !overlaps.contains { $0.frame.contains(point) } } ?? center
    }

    private static func postClick(at point: CGPoint, button: CGMouseButton, flags: CGEventFlags = [], count: Int = 1) -> Bool {
        let (down, up): (CGEventType, CGEventType) = button == .right ? (.rightMouseDown, .rightMouseUp) : (.leftMouseDown, .leftMouseUp)
        guard let event = CGEvent(mouseEventSource: nil, mouseType: down, mouseCursorPosition: point, mouseButton: button) else {
            debugLog("Failed to create mouse event; check Accessibility permission")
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
