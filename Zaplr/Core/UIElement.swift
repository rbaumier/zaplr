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
struct UIElement {
    let title: String
    let role: String
    let frame: CGRect
    var searchAliases: [String] = []
    let axElement: AXUIElement?
    let isFromMainContent: Bool

    static let textInputRoles: Set<String> = ["AXTextField", "AXTextArea", "AXSearchField"]

    var isTextInput: Bool { Self.textInputRoles.contains(role) }

    /// Value attribute is settable and the role is a text input (radio buttons, checkboxes, tabs… also have settable values).
    var isEditable: Bool {
        guard let axElement else { return true }
        let nonTextRoles: Set<String> = ["AXRadioButton", "AXCheckBox", "AXPopUpButton", "AXTab", "AXButton"]
        return AX.isSettable(axElement, kAXValueAttribute) && !nonTextRoles.contains(role)
    }

    func isVisible(in mode: FilterMode) -> Bool {
        mode == .all || isEditable
    }

    /// Same visual element: identity of the AX node when available, else title + frame.
    func isSame(as other: UIElement) -> Bool {
        if let mine = axElement, let theirs = other.axElement { return CFEqual(mine, theirs) }
        return frame == other.frame && title == other.title
    }
}

// SAFETY: elements are built during extraction then only read; AX refs are dereferenced on the main thread.
extension UIElement: @unchecked Sendable {}
