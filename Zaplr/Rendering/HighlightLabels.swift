import AppKit
import Carbon.HIToolbox

/// Which text, if any, sits next to each highlighted element.
enum HighlightLabels {
    /// The keys of ⌘1–⌘5, in result order.
    static let shortcutKeyCodes = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5].map(UInt16.init)
    static var shortcutCount: Int { shortcutKeyCodes.count }
    private static let titleLengthMax = 10

    /// The first `shortcutCount` results get "title ⌘N"; others get their title only when it is not readable on screen.
    static func labels(for elements: [UIElement]) -> [String?] {
        elements.enumerated().map { index, element in
            let title = shortTitle(element.title)
            if index < shortcutCount { return "\(title) ⌘\(index + 1)" }
            return needsLabel(element) ? title : nil
        }
    }

    static func shortTitle(_ title: String) -> String {
        let stripped = ["https://www.", "https://"].first(where: title.hasPrefix).map { String(title.dropFirst($0.count)) } ?? title
        return String(stripped.prefix(titleLengthMax))
    }

    /// Icons, truncated titles, icon-only web controls and containers without visible text need a label.
    static func needsLabel(_ element: UIElement) -> Bool {
        if element.role == "AXImage" || element.role == "AXGraphic" { return true }
        // Covers icon-only buttons whose sized glyph Chromium exposes as AXStaticText.
        let titleWidth = (element.title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 13)]).width
        return titleWidth > element.frame.width || !element.hasVisibleText
    }
}
