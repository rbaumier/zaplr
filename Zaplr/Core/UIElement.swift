import Foundation
import ApplicationServices

// MARK: - Navigation Direction

/// Direction for spatial navigation
enum NavigationDirection {
    case up
    case down
    case left
    case right
}

// MARK: - Filter Mode

/// Filter mode for element visibility
enum FilterMode: String {
    case all = "All"
    case input = "Input"

    /// Human-readable display name
    var displayName: String {
        switch self {
        case .all:
            return "All Elements"
        case .input:
            return "Filter: Input"
        }
    }

    /// Check if element should be visible in this mode
    func shouldShow(element: UIElement) -> Bool {
        switch self {
        case .all:
            return true
        case .input:
            return element.hasAnyRole([AXRole.textField, AXRole.textArea])
        }
    }
}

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
    case staticTextSearchKey = "AXStaticTextSearchKey"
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
    let labelFrame: CGRect?  // Frame of first StaticText child, if exists
    let source: ElementSource
    let isFromMainContent: Bool

    var axElement: AXUIElement? {
        return source.axElement
    }

    var searchableText: String {
        "\(title) \(role)"
    }

    /// Returns true if this element is static text
    var isStaticText: Bool {
        return role == AXRole.staticText.rawValue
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

    /// Check if this element has any StaticText children (visible text)
    /// Returns true if element contains visible text content
    func hasStaticTextChild() -> Bool {
        guard let element = axElement else { return false }

        // Get children array
        var children: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            element,
            kAXChildrenAttribute as CFString,
            &children
        )

        guard result == .success,
              let childrenArray = children as? [AXUIElement] else {
            return false
        }

        // Check if any child is StaticText
        for child in childrenArray {
            var roleValue: AnyObject?
            guard AXUIElementCopyAttributeValue(
                child,
                kAXRoleAttribute as CFString,
                &roleValue
            ) == .success,
                  let childRole = roleValue as? String else {
                continue
            }

            if childRole == AXRole.staticText.rawValue {
                return true
            }
        }

        return false
    }

    /// Get the frame of the first StaticText child
    /// Returns nil if no StaticText child exists
    /// Used for label-based spatial navigation
    func getStaticTextChildFrame() -> CGRect? {
        guard let element = axElement else { return nil }

        // Get children array
        var children: AnyObject?
        let result = AXUIElementCopyAttributeValue(
            element,
            kAXChildrenAttribute as CFString,
            &children
        )

        guard result == .success,
              let childrenArray = children as? [AXUIElement] else {
            return nil
        }

        // Find first StaticText child
        for child in childrenArray {
            var roleValue: AnyObject?
            guard AXUIElementCopyAttributeValue(
                child,
                kAXRoleAttribute as CFString,
                &roleValue
            ) == .success,
                  let childRole = roleValue as? String else {
                continue
            }

            if childRole == AXRole.staticText.rawValue {
                // Get frame of this StaticText
                var positionValue: AnyObject?
                var sizeValue: AnyObject?
                AXUIElementCopyAttributeValue(
                    child,
                    kAXPositionAttribute as CFString,
                    &positionValue
                )
                AXUIElementCopyAttributeValue(
                    child,
                    kAXSizeAttribute as CFString,
                    &sizeValue
                )

                var point = CGPoint.zero
                var size = CGSize.zero
                if let positionValue = positionValue {
                    AXValueGetValue(positionValue as! AXValue, .cgPoint, &point)
                }
                if let sizeValue = sizeValue {
                    AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
                }

                return CGRect(origin: point, size: size)
            }
        }

        return nil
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

    /// Get the first child heading element if it exists
    /// Returns a UIElement for the heading child
    func getHeadingChild() -> UIElement? {
        guard let element = axElement else { return nil }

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
            return nil
        }

        // Check first child's role
        var roleValue: AnyObject?
        guard AXUIElementCopyAttributeValue(
            firstChild,
            kAXRoleAttribute as CFString,
            &roleValue
        ) == .success,
              let childRole = roleValue as? String,
              childRole == AXRole.heading.rawValue else {
            return nil
        }

        // Get heading's title
        var titleValue: AnyObject?
        AXUIElementCopyAttributeValue(
            firstChild,
            kAXTitleAttribute as CFString,
            &titleValue
        )
        let title = (titleValue as? String) ?? ""

        // Get heading's frame
        var positionValue: AnyObject?
        var sizeValue: AnyObject?
        AXUIElementCopyAttributeValue(
            firstChild,
            kAXPositionAttribute as CFString,
            &positionValue
        )
        AXUIElementCopyAttributeValue(
            firstChild,
            kAXSizeAttribute as CFString,
            &sizeValue
        )

        var point = CGPoint.zero
        var size = CGSize.zero
        if let positionValue = positionValue {
            AXValueGetValue(positionValue as! AXValue, .cgPoint, &point)
        }
        if let sizeValue = sizeValue {
            AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        }

        let frame = CGRect(origin: point, size: size)

        return UIElement(
            title: title,
            role: AXRole.heading.rawValue,
            frame: frame,
            axElement: firstChild,
            isFromMainContent: self.isFromMainContent
        )
    }

    // MARK: - Initializers

    /// Initialize from Swift AX extraction
    init(title: String, role: String, frame: CGRect, labelFrame: CGRect? = nil, axElement: AXUIElement, isFromMainContent: Bool) {
        self.title = title
        self.role = role
        self.frame = frame
        self.labelFrame = labelFrame
        self.source = .swift(axElement)
        self.isFromMainContent = isFromMainContent
    }

    /// Initialize from Rust extraction
    init(title: String, role: String, frame: CGRect, labelFrame: CGRect? = nil, isFromMainContent: Bool) {
        self.title = title
        self.role = role
        self.frame = frame
        self.labelFrame = labelFrame
        self.source = .rust
        self.isFromMainContent = isFromMainContent
    }
}
