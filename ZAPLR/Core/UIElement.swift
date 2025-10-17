import Foundation
import ApplicationServices

struct UIElement {
    let title: String
    let role: String
    let frame: CGRect
    let axElement: AXUIElement?  // Optional - nil for Rust extraction

    var searchableText: String {
        "\(title) \(role)"
    }
}
