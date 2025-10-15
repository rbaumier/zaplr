import Foundation
import ApplicationServices

struct UIElement {
    let title: String
    let role: String
    let frame: CGRect
    let axElement: AXUIElement

    var searchableText: String {
        "\(title) \(role)"
    }
}
