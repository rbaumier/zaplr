import Foundation
import ApplicationServices

// MARK: - Accessibility Constants

/// Type-safe accessibility role constants
/// Used for role comparisons instead of string literals
enum AXRole: String {
    case staticText = "AXStaticText"
    case link = "AXLink"
    case button = "AXButton"
    case textField = "AXTextField"
    case image = "AXImage"
    case graphic = "AXGraphic"
    case group = "AXGroup"
    case cell = "AXCell"
    case row = "AXRow"
    case outlineRow = "AXOutlineRow"
    case webArea = "AXWebArea"
    case application = "AXApplication"
    case window = "AXWindow"
    case list = "AXList"
    case outline = "AXOutline"
    case table = "AXTable"
    case scrollArea = "AXScrollArea"
    case scrollBar = "AXScrollBar"
    case toolbar = "AXToolbar"
    case menu = "AXMenu"
    case menuBar = "AXMenuBar"
    case menuBarItem = "AXMenuBarItem"
    case menuItem = "AXMenuItem"
    case popUpButton = "AXPopUpButton"
    case radioButton = "AXRadioButton"
    case checkBox = "AXCheckBox"
    case textArea = "AXTextArea"
    case document = "AXDocument"
    case splitter = "AXSplitter"
    case heading = "AXHeading"

    // Special buttons
    case closeButton = "AXCloseButton"
    case minimizeButton = "AXMinimizeButton"
    case zoomButton = "AXZoomButton"
    case fullScreenButton = "AXFullScreenButton"
}

/// Type-safe accessibility attribute constants
enum AXAttribute: String {
    case uiElementsForSearchPredicate = "AXUIElementsForSearchPredicate"
    case visibleOnly = "AXVisibleOnly"
    case immediateDescendantsOnly = "AXImmediateDescendantsOnly"
    case searchKey = "AXSearchKey"
    case direction = "AXDirection"
    case resultsLimit = "AXResultsLimit"
    case directionNext = "AXDirectionNext"

    // Search keys for specific element types
    case buttonSearchKey = "AXButtonSearchKey"
    case checkBoxSearchKey = "AXCheckBoxSearchKey"
    case linkSearchKey = "AXLinkSearchKey"
    case textFieldSearchKey = "AXTextFieldSearchKey"
    case graphicSearchKey = "AXGraphicSearchKey"
    case radioGroupSearchKey = "AXRadioGroupSearchKey"
    case controlSearchKey = "AXControlSearchKey"
}

// MARK: - Element Source

/// Tracks whether a UIElement was extracted via Swift or Rust
enum ElementSource {
    case swift(AXUIElement)
    case rust

    var axElement: AXUIElement? {
        switch self {
        case .swift(let element): return element
        case .rust: return nil
        }
    }
}

struct UIElement {
    let title: String
    let role: String  // Keep String for Rust FFI compatibility
    let frame: CGRect
    let source: ElementSource
    let isFromMainContent: Bool

    var axElement: AXUIElement? {
        return source.axElement
    }

    var searchableText: String {
        "\(title) \(role)"
    }

    // MARK: - Type-safe role checking

    /// Check if this element has the specified role
    func hasRole(_ axRole: AXRole) -> Bool {
        return role == axRole.rawValue
    }

    /// Check if this element's role matches any of the specified roles
    func hasAnyRole(_ roles: [AXRole]) -> Bool {
        return roles.contains { role == $0.rawValue }
    }

    /// Check if this element's first child is a heading
    /// Used for Google Search: main result links have structure <a><h3>Title</h3></a>
    func hasHeadingAsFirstChild() -> Bool {
        guard let element = axElement else { return false }

        // Get children array
        var children: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            element,
            kAXChildrenAttribute as CFString,
            &children
        )

        guard result == .success,
              let childrenArray = children as? [AXUIElement],
              let firstChild = childrenArray.first else {
            return false
        }

        // Check first child's role
        var roleValue: AnyObject?
        guard AXUIElementCopyAttributeValue(
            firstChild,
            kAXRoleAttribute as CFString,
            &roleValue
        ) == .success,
              let childRole = roleValue as? String else {
            return false
        }

        return childRole == AXRole.heading.rawValue
    }

    // MARK: - Initializers

    /// Initialize from Swift AX extraction
    init(title: String, role: String, frame: CGRect, axElement: AXUIElement, isFromMainContent: Bool) {
        self.title = title
        self.role = role
        self.frame = frame
        self.source = .swift(axElement)
        self.isFromMainContent = isFromMainContent
    }

    /// Initialize from Rust extraction
    init(title: String, role: String, frame: CGRect, isFromMainContent: Bool) {
        self.title = title
        self.role = role
        self.frame = frame
        self.source = .rust
        self.isFromMainContent = isFromMainContent
    }
}
