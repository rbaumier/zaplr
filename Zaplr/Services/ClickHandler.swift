import AppKit
import ApplicationServices

/// Clicks or focuses a target element in another app.
enum ClickHandler {
    private static let edgePadding: CGFloat = 5
    /// AXPress is only reliable on menu items (e.g. web menus in Electron apps); other web elements report success without clicking.
    private static let reliablePressRoles: Set<String> = ["AXMenuItem"]

    static func click(_ element: UIElement, type: ClickType, targetApp: NSRunningApplication?, allElements: [UIElement]) {
        targetApp?.activate()
        // AXPress on text fields does not reliably focus them.
        if type == .normal, element.isTextInput {
            focus(element)
            return
        }
        let isBrowser = Browsers.contains(targetApp?.bundleIdentifier)
        if type == .normal, !isBrowser, reliablePressRoles.contains(element.role), let axElement = element.axElement,
           AXUIElementPerformAction(axElement, kAXPressAction as CFString) == .success {
            return
        }

        let point: CGPoint
        if isBrowser, element.role == "AXLink", element.frame.height > 25 {
            // Wrapped links report a bounding box whose center may be plain text; the top-right corner is on the link's first line.
            let inset = max(edgePadding, element.frame.height * 0.25)
            point = CGPoint(x: element.frame.maxX - inset, y: element.frame.minY + inset)
        } else {
            point = safeClickPoint(for: element, among: allElements)
        }

        switch type {
        case .normal: postClick(at: point, button: .left, count: targetApp?.bundleIdentifier == Browsers.finder && isFinderFileItem(element) ? 2 : 1)
        case .cmdClick: postClick(at: point, button: .left, flags: .maskCommand)
        case .rightClick: postClick(at: point, button: .right)
        }
    }

    /// Finder opens files on double-click. Its sidebar holds the same rows and cells in an outline
    /// without the file list's "ListView" identifier; sidebar items and buttons take a single click.
    private static func isFinderFileItem(_ element: UIElement) -> Bool {
        guard element.role == "AXCell" || element.role == "AXRow", let axElement = element.axElement else { return false }
        var ancestor = AX.parent(axElement)
        for _ in 0..<3 {
            guard let current = ancestor else { return true }
            if AX.role(current) == "AXOutline" { return AX.string(current, "AXIdentifier") == "ListView" }
            ancestor = AX.parent(current)
        }
        return true
    }

    /// Gives keyboard focus to the element, or to its nearest focusable ancestor.
    static func focus(_ element: UIElement, targetApp: NSRunningApplication? = nil) {
        targetApp?.activate()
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
    static func safeClickPoint(for target: UIElement, among elements: [UIElement]) -> CGPoint {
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

    private static func postClick(at point: CGPoint, button: CGMouseButton, flags: CGEventFlags = [], count: Int = 1) {
        let (down, up): (CGEventType, CGEventType) = button == .right ? (.rightMouseDown, .rightMouseUp) : (.leftMouseDown, .leftMouseUp)
        guard let event = CGEvent(mouseEventSource: nil, mouseType: down, mouseCursorPosition: point, mouseButton: button) else {
            debugLog("Failed to create mouse event; check Accessibility permission")
            return
        }
        event.flags = flags
        for clickState in 1...count {
            event.setIntegerValueField(.mouseEventClickState, value: Int64(clickState))
            event.type = down
            event.post(tap: .cgSessionEventTap)
            event.type = up
            event.post(tap: .cgSessionEventTap)
        }
    }
}
