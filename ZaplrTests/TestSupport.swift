import CoreGraphics
@testable import Zaplr

/// An element without an AX node; its AX facts default to an editable element that shows its own text.
func element(_ title: String, role: String = "AXButton", x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, aliases: [String] = [], isEditable: Bool = true, hasVisibleText: Bool = true) -> UIElement {
    UIElement(title: title, role: role, frame: CGRect(x: x, y: y, width: width, height: height), searchAliases: aliases, axElement: nil, isEditable: isEditable, hasVisibleText: hasVisibleText)
}
