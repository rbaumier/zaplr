import AppKit

/// Which text, if any, sits next to each highlighted element.
enum HighlightLabels {
    static let shortcutCount = 5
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
        if titleWidth > element.frame.width { return true }
        guard let axElement = element.axElement else { return false }

        let children = AX.children(axElement)
        guard !children.isEmpty else {
            // Native leaves render their own text; web inputs show their value; web buttons/links without AX children are icon-only.
            let selfLabelledRoles: Set<String> = ["AXTextField", "AXTextArea", "AXSearchField", "AXComboBox", "AXPopUpButton", "AXCheckBox", "AXRadioButton"]
            return element.isFromMainContent && !selfLabelledRoles.contains(element.role)
        }
        return !containsVisibleText(children, depth: 3)
    }

    /// Static text larger than 2×2 (sr-only text is 0×0 or 1×1), or a text input with a value.
    private static func containsVisibleText(_ elements: [AXUIElement], depth: Int) -> Bool {
        guard depth > 0 else { return false }
        return elements.contains { element in
            let role = AX.role(element)
            if role == "AXStaticText" {
                let size = AX.frame(element).size
                if size.width > 2, size.height > 2 { return true }
            }
            if let role, UIElement.textInputRoles.contains(role), AX.string(element, kAXValueAttribute)?.isEmpty == false {
                return true
            }
            return containsVisibleText(AX.children(element), depth: depth - 1)
        }
    }
}
