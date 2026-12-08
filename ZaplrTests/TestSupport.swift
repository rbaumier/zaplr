import CoreGraphics
@testable import Zaplr

/// An element without an AX node: AX-dependent checks fall back to their defaults.
func element(_ title: String, role: String = "AXButton", _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, aliases: [String] = []) -> UIElement {
    UIElement(title: title, role: role, frame: CGRect(x: x, y: y, width: width, height: height), searchAliases: aliases, axElement: nil, isFromMainContent: false)
}
