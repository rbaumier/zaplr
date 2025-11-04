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

struct UIElement {
    let title: String
    let role: String  // Keep as String for Rust compatibility
    let frame: CGRect
    let axElement: AXUIElement?  // Optional - nil for Rust extraction
    let isFromMainContent: Bool  // True if element is from main content area (e.g., web content in browsers)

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
}
