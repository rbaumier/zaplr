import Foundation
import ApplicationServices

struct UIElement {
    let title: String
    let role: String
    let frame: CGRect
    let axElement: AXUIElement?  // Optional - nil for Rust extraction
    let isFromMainContent: Bool  // True if element is from main content area (e.g., web content in browsers)

    var searchableText: String {
        "\(title) \(role)"
    }
}
