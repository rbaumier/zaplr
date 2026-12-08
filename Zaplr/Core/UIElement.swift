import ApplicationServices

enum NavigationDirection: UInt8 {
    // Raw values are the Rust spatial navigation encoding.
    case up = 0, down, left, right
}

enum FilterMode {
    case all
    case input
}

enum ClickType {
    case normal
    case cmdClick
    case rightClick
}

/// An on-screen element the user can target. `axElement` is nil only for synthetic elements (tests).
/// Every AX fact is read at extraction, off the main thread: reading an element never calls AX.
struct UIElement {
    let title: String
    let role: String
    /// AX global space: origin at the top-left of the primary screen, y down.
    let frame: CGRect
    var searchAliases: [String] = []
    let axElement: AXUIElement?
    let isFromMainContent: Bool
    /// Settable value on a text-like role (radio buttons, checkboxes, tabs… also have settable values).
    let isEditable: Bool
    /// Shows readable text of its own on screen, so its box needs no title label.
    let hasVisibleText: Bool

    static let textInputRoles: Set<String> = ["AXTextField", "AXTextArea", "AXSearchField"]

    var isTextInput: Bool { Self.textInputRoles.contains(role) }

    func isVisible(in mode: FilterMode) -> Bool {
        mode == .all || isEditable
    }

    /// Same visual element: identity of the AX node when available, else title + frame.
    func isSame(as other: UIElement) -> Bool {
        if let mine = axElement, let theirs = other.axElement { return CFEqual(mine, theirs) }
        return frame == other.frame && title == other.title
    }
}

// SAFETY: every property is immutable once extracted, and AXUIElement is an immutable CFType usable from any thread.
extension UIElement: @unchecked Sendable {}
