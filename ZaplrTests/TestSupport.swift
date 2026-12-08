import CoreGraphics
@testable import Zaplr

/// An element without an AX node, classified from its role alone; it shows its own text by default.
func element(_ title: String, role: String = "AXButton", x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, aliases: [String] = [], isWebContent: Bool = false, hasVisibleText: Bool = true) -> UIElement {
    UIElement(
        title: title,
        role: role,
        kind: ElementKind(role: role, subrole: nil, isValueSettable: false, isInEditableContent: false),
        frame: CGRect(x: x, y: y, width: width, height: height),
        searchAliases: aliases,
        axElement: nil,
        isWebContent: isWebContent,
        hasVisibleText: hasVisibleText
    )
}
