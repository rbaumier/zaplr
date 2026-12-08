import ApplicationServices

enum FilterMode {
    case all
    case input
}

enum ClickType {
    case normal
    case cmdClick
    case rightClick
}

/// What a target is for the user, computed once at extraction: the input filter, focus-instead-of-click
/// and the title strategy all derive from it.
enum ElementKind: Equatable {
    /// Accepts typed text: Return focuses it instead of clicking.
    case textInput
    case toggle
    /// Shows its current value and opens a menu (pop-up button, non-editable combo box).
    case popUp
    case link
    case button
    case menuItem
    case listItem
    case tab
    case other

    /// `isValueSettable` is an IPC, so it is only evaluated for roles whose kind depends on it.
    init(role: String, subrole: String?, isValueSettable: @autoclosure () -> Bool) {
        switch role {
        case "AXTextField", "AXTextArea", "AXSearchField": self = .textInput
        // Google's search box is `<textarea role=combobox>`: editable combo boxes take text.
        case "AXComboBox": self = isValueSettable() ? .textInput : .popUp
        case "AXPopUpButton", "AXMenuButton": self = .popUp
        // Chrome maps role="tab" to a radio button with this subrole.
        case "AXRadioButton" where subrole == "AXTabButton": self = .tab
        case "AXTab": self = .tab
        case "AXCheckBox", "AXRadioButton": self = .toggle
        case "AXLink": self = .link
        case "AXButton": self = .button
        case "AXMenuItem", "AXMenuBarItem": self = .menuItem
        case "AXRow", "AXCell": self = .listItem
        // Their settable value is the selected child or a number, not text.
        case "AXRadioGroup", "AXTabGroup", "AXSlider", "AXIncrementor", "AXScrollBar", "AXColorWell": self = .other
        // Any other role with a settable value is an editable area (e.g. contenteditable).
        default: self = isValueSettable() ? .textInput : .other
        }
    }
}

/// An on-screen element the user can target. `axElement` is nil only for synthetic elements (tests).
/// Every AX fact is read at extraction, off the main thread: reading an element never calls AX.
struct UIElement {
    let title: String
    let role: String
    let kind: ElementKind
    /// AX global space: origin at the top-left of the primary screen, y down.
    let frame: CGRect
    let searchAliases: [String]
    let axElement: AXUIElement?
    /// Inside an AXWebArea (browsers, Electron apps).
    let isWebContent: Bool
    /// Shows readable text of its own on screen, so its box needs no title label.
    let hasVisibleText: Bool

    var isTextInput: Bool { kind == .textInput }

    func isVisible(in mode: FilterMode) -> Bool {
        mode == .all || isTextInput
    }

    /// Same visual element: identity of the AX node when available, else title + frame.
    func isSame(as other: UIElement) -> Bool {
        if let mine = axElement, let theirs = other.axElement { return CFEqual(mine, theirs) }
        return frame == other.frame && title == other.title
    }
}

// SAFETY: every property is immutable once extracted, and AXUIElement is an immutable CFType usable from any thread.
extension UIElement: @unchecked Sendable {}
