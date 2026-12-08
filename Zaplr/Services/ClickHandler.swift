import AppKit
import ApplicationServices

/// Clicks or focuses a target element in another app. Everything runs off the main thread: a hung target blocks
/// each AX call for the messaging timeout.
enum ClickHandler {
    private static let edgePadding: CGFloat = 5
    /// Finder file-browser items (list, icon, column, gallery views); see `finderClickCount`.
    private static let finderItemRoles: Set<String> = ["AXCell", "AXRow", "AXImage", "AXGroup"]
    /// Bounds every parent walk: a cyclic or broken AX tree must not loop.
    private static let maxChainLength = 64

    /// Returns false when nothing was done (the caller beeps).
    nonisolated static func click(_ element: UIElement, type: ClickType, bundleIdentifier: String?, allElements: [UIElement]) async -> Bool {
        guard let axElement = element.axElement else { return false }
        // AXPress on text fields does not reliably focus them; a field that refuses focus gets a click instead.
        if type == .normal, element.isTextInput, focusElementOrAncestor(axElement) { return true }

        var pid: pid_t = 0
        guard AXUIElementGetPid(axElement, &pid) == .success else { return false }
        await waitUntilFrontmost(pid)
        if type == .rightClick, AXUIElementPerformAction(axElement, kAXShowMenuAction as CFString) == .success { return true }
        // The element may have moved since extraction, or something else may now cover it (layout shift, a hostile
        // page or app): click where it is now, and only if the element under that point is acceptable.
        let point = clickPoint(for: element, at: AX.frame(axElement), among: allElements, isWebContent: element.isWebContent)
        guard hitIsAccepted(at: point, target: axElement, isWebContent: element.isWebContent, pid: pid, allElements: allElements) else {
            // AXPress on web content reports success without clicking: there, a refused hit beeps.
            return type == .normal && !element.isWebContent && press(axElement)
        }

        switch type {
        case .normal:
            let count = bundleIdentifier == Finder.bundleIdentifier
                ? finderClickCount(role: element.role, outlineIdentifier: nearestOutlineIdentifier(axElement)) : 1
            return postClick(at: point, button: .left, count: count)
        case .cmdClick: return postClick(at: point, button: .left, flags: .maskCommand)
        case .rightClick: return postClick(at: point, button: .right)
        }
    }

    /// Gives keyboard focus to the element, or to its nearest focusable ancestor. False when neither took it.
    nonisolated static func focus(_ element: UIElement) async -> Bool {
        guard let axElement = element.axElement else { return false }
        return focusElementOrAncestor(axElement)
    }

    /// Whether a click at the hit-tested element reaches the target. Chains run from a node up its ancestors (to the
    /// application element unless capped); `others` are the other extracted elements.
    /// - Never a hit inside another extracted element nested in the target: that element would take the click
    ///   (a bookmark button inside a card link, when the center is the only free point).
    /// - Web content (a page may be hostile): only the target or one of its descendants.
    /// - Native apps often hit-test to a wrapper or twin of the target (Chromium tab strips, Finder column headers):
    ///   any node whose frame contains the point and that is the target's ancestor, descendant, or in its window.
    static func acceptsHit<Node: Hashable>(hitChain: [Node], targetChain: [Node], others: Set<Node>, isWebContent: Bool, hitContainsPoint: Bool) -> Bool {
        // `branch`: the hit's first node in the target's chain. `shared`: that node's place there (0: the target).
        guard let branch = hitChain.firstIndex(where: targetChain.contains),
              let shared = targetChain.firstIndex(of: hitChain[branch]) else { return false }
        if shared == 0, hitChain[..<branch].contains(where: others.contains) { return false }
        if isWebContent { return shared == 0 }
        // Shared at the hit itself: an ancestor. Shared below the application element (the chain's last node): the
        // target's window or a node inside it, descendants included.
        return hitContainsPoint && (branch == 0 || shared < targetChain.count - 1)
    }

    /// `safeClickPoint` in the visible part of `current` (the target's current, unclipped frame), except for wrapped
    /// web links: their bounding box's center may be plain text, so the top-right corner (on the link's first line)
    /// wins unless another element covers it. The part still inside the extracted (visible) frame is visible; an
    /// element that moved out of it entirely is clicked in its current frame.
    static func clickPoint(for target: UIElement, at current: CGRect, among elements: [UIElement], isWebContent: Bool) -> CGPoint {
        let visible = current.intersection(target.frame)
        let frame = visible.isEmpty ? current : visible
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
    private static func waitUntilFrontmost(_ pid: pid_t) async {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return }
        let deadline = ContinuousClock.now + .milliseconds(250)
        while !app.isActive, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    /// The topmost element at `point` (any app) belongs to `pid` and `acceptsHit` it.
    private static func hitIsAccepted(at point: CGPoint, target: AXUIElement, isWebContent: Bool, pid: pid_t, allElements: [UIElement]) -> Bool {
        var hit: AXUIElement?
        var hitPid: pid_t = 0
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &hit) == .success,
              let hit, AXUIElementGetPid(hit, &hitPid) == .success, hitPid == pid else { return false }
        // Web content only accepts the target or its descendants: its ancestors are not needed.
        let targetChain = isWebContent ? [target] : ancestorChain(from: target, through: { _ in false })
        let others = Set(allElements.compactMap(\.axElement)).subtracting([target])
        return acceptsHit(hitChain: ancestorChain(from: hit, through: targetChain.contains), targetChain: targetChain,
                          others: others, isWebContent: isWebContent, hitContainsPoint: AX.frame(hit).contains(point))
    }

    /// `element` and its ancestors, up to the application element or the first node that is `last`.
    private static func ancestorChain(from element: AXUIElement, through last: (AXUIElement) -> Bool) -> [AXUIElement] {
        var chain = [element]
        while chain.count < maxChainLength, !last(chain[chain.count - 1]), let parent = AX.parent(chain[chain.count - 1]) {
            chain.append(parent)
        }
        return chain
    }

    private static func press(_ element: AXUIElement) -> Bool {
        AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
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
