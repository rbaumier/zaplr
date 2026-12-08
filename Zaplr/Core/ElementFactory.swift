import ApplicationServices

/// Turns an AX node into a targetable `UIElement`, or rejects it.
enum ElementFactory {
    private static let windowControlSubroles: Set<String> = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]
    private static let listMarkerCharacters: Set<Character> = ["•", "◦", "▪", "▫", "▸", "▹", "‣", "⁃", "◾", "◽", "■", "□", "●", "○"]
    private static let rolesSkippedWithoutText: Set<String> = ["AXImage", "AXGroup", "AXGenericElement"]
    private static let rolesKeptWithoutText: Set<String> = ["AXLink", "AXButton", "AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]
    private static let minimumSide: CGFloat = 5

    static func make(from axElement: AXUIElement, bundleIdentifier: String? = nil, isFromMainContent: Bool = true, preloaded: [String: AnyObject] = [:]) -> UIElement? {
        guard let role = AX.role(axElement) else { return nil }
        let subrole = AX.string(axElement, kAXSubroleAttribute)

        // SECURITY: never expose password fields.
        if subrole == "AXSecureTextField" { return nil }
        if let subrole, windowControlSubroles.contains(subrole) { return nil }
        if role == "AXListMarker" { return nil }
        if preloaded[kAXHiddenAttribute] as? Bool == true { return nil }

        let isInput = UIElement.textInputRoles.contains(role)
        var (title, aliases) = isInput ? inputTitle(axElement) : contentTitle(axElement, preloaded: preloaded)

        if role == "AXStaticText", title.count == 1, let character = title.first, listMarkerCharacters.contains(character) {
            return nil
        }

        if title.isEmpty {
            if rolesSkippedWithoutText.contains(role) || subrole.map(rolesSkippedWithoutText.contains) == true { return nil }
            guard rolesKeptWithoutText.contains(role) else { return nil }
            let fallback = isInput ? (AX.text(axElement, kAXPlaceholderValueAttribute) ?? role) : (subrole ?? role)
            title = fallback.replacingOccurrences(of: "AX", with: "")
        }

        let frame = AX.frame(axElement, preloaded: preloaded)
        guard frame.width >= minimumSide, frame.height >= minimumSide else { return nil }

        // Finder rows are containers; their first cell (the file name) is extracted instead.
        if bundleIdentifier == Browsers.finder, role == "AXRow" || role == "AXOutlineRow" { return nil }

        return UIElement(title: title, role: role, frame: frame, searchAliases: aliases, axElement: axElement, isFromMainContent: isFromMainContent)
    }

    /// Inputs: label sibling → title → aria-label → placeholder. Aliases: unused placeholder + current value.
    private static func inputTitle(_ element: AXUIElement) -> (String, [String]) {
        let placeholder = AX.text(element, kAXPlaceholderValueAttribute)
        let title = labelSibling(of: element)
            ?? AX.text(element, kAXTitleAttribute)
            ?? AX.text(element, kAXDescriptionAttribute)
            ?? placeholder
            ?? ""
        var aliases: [String] = []
        if let placeholder, title != placeholder { aliases.append(placeholder) }
        if let value = AX.text(element, kAXValueAttribute) { aliases.append(value) }
        return (title, aliases)
    }

    private static let contentAttributes = [kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXValueAttribute]

    /// Non-inputs: title → desc → help → value, then the same on children, then descendant static texts.
    private static func contentTitle(_ element: AXUIElement, preloaded: [String: AnyObject]) -> (String, [String]) {
        let children = preloaded[kAXChildrenAttribute] as? [AXUIElement] ?? AX.children(element)

        if let (title, attribute) = firstText(of: element) {
            // aria-label/help/value can differ from the visible text: make the visible text searchable too.
            let aliases = attribute == kAXTitleAttribute ? [] : staticTexts(in: children, depth: 10).filter { $0 != title }
            return (title, aliases)
        }
        // Icon links (e.g. HN upvote) carry their text on a child.
        if let title = children.lazy.compactMap({ firstText(of: $0)?.0 }).first {
            return (title, [])
        }
        // <div> buttons with nested <span> text nodes.
        return (staticTexts(in: children, depth: 5).joined(separator: " "), [])
    }

    private static func firstText(of element: AXUIElement) -> (String, String)? {
        contentAttributes.lazy.compactMap { attribute in AX.text(element, attribute).map { ($0, attribute) } }.first
    }

    private static func staticTexts(in elements: [AXUIElement], depth: Int) -> [String] {
        guard depth > 0 else { return [] }
        return elements.flatMap { element in
            staticText(element).map { [$0] } ?? staticTexts(in: AX.children(element), depth: depth - 1)
        }
    }

    private static func staticText(_ element: AXUIElement) -> String? {
        guard let role = AX.role(element), role == "AXStaticText" || role == "AXLabel" else { return nil }
        return AX.text(element, kAXValueAttribute)
    }

    /// `<label>Text</label><input>`: the previous sibling's text (or a group's first text), else any sibling text.
    private static func labelSibling(of element: AXUIElement) -> String? {
        guard let parent = AX.parent(element) else { return nil }
        let siblings = AX.children(parent)
        guard let index = siblings.firstIndex(where: { CFEqual($0, element) }) else { return nil }

        if index > 0 {
            let previous = siblings[index - 1]
            if let text = staticText(previous) { return text }
            if AX.role(previous) == "AXGroup", let text = AX.children(previous).lazy.compactMap(staticText).first { return text }
        }
        return siblings.lazy.filter { !CFEqual($0, element) }.compactMap(staticText).first
    }
}
