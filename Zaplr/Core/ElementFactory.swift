import ApplicationServices

/// Turns an AX node into a targetable `UIElement`, or rejects it.
enum ElementFactory {
    private static let windowControlSubroles: Set<String> = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]
    private static let listMarkerCharacters: Set<Character> = ["•", "◦", "▪", "▫", "▸", "▹", "‣", "⁃", "◾", "◽", "■", "□", "●", "○"]
    private static let rolesSkippedWithoutText: Set<String> = ["AXImage", "AXGroup", "AXGenericElement"]
    private static let rolesKeptWithoutText: Set<String> = ["AXLink", "AXButton", "AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]
    private static let minimumSide: CGFloat = 5
    /// Bounds the fuzzy search cost: a text area's whole contents would otherwise become an alias.
    private static let textLengthMax = 200
    /// Roles whose settable value is a state (checked, selected…), not text.
    private static let nonTextRoles: Set<String> = ["AXRadioButton", "AXCheckBox", "AXPopUpButton", "AXTab", "AXButton"]
    /// Leaves that render their own text: native controls, and web inputs showing their value.
    private static let selfLabelledRoles: Set<String> = ["AXTextField", "AXTextArea", "AXSearchField", "AXComboBox", "AXPopUpButton", "AXCheckBox", "AXRadioButton"]

    enum Rejection: Error {
        /// Smaller than `minimumSide`: an sr-only node whose visible parent may stand in for it.
        case tooSmall
        case excluded
    }

    /// Every caller of `make` reads these in one IPC (`AX.attributes`).
    static let batchedAttributes = [
        kAXRoleAttribute, kAXSubroleAttribute, kAXChildrenAttribute, kAXPositionAttribute, kAXSizeAttribute, kAXHiddenAttribute,
    ]

    /// `attributes` holds the `batchedAttributes` of `axElement`; `isWebContent` means inside an AXWebArea.
    static func make(from axElement: AXUIElement, attributes: [String: AnyObject], isWebContent: Bool) -> Result<UIElement, Rejection> {
        guard let role = attributes[kAXRoleAttribute] as? String else { return .failure(.excluded) }
        let subrole = attributes[kAXSubroleAttribute] as? String

        // SECURITY: never expose password fields.
        if subrole == "AXSecureTextField" { return .failure(.excluded) }
        if let subrole, windowControlSubroles.contains(subrole) { return .failure(.excluded) }
        if role == "AXListMarker" { return .failure(.excluded) }
        if attributes[kAXHiddenAttribute] as? Bool == true { return .failure(.excluded) }

        let isInput = UIElement.textInputRoles.contains(role)
        let children = attributes[kAXChildrenAttribute] as? [AXUIElement] ?? []
        var (title, aliases) = isInput ? inputTitle(axElement) : contentTitle(axElement, children: children)

        if role == "AXStaticText", title.count == 1, let character = title.first, listMarkerCharacters.contains(character) {
            return .failure(.excluded)
        }

        if title.isEmpty {
            if rolesSkippedWithoutText.contains(role) || subrole.map(rolesSkippedWithoutText.contains) == true { return .failure(.excluded) }
            guard rolesKeptWithoutText.contains(role) else { return .failure(.excluded) }
            // An input's placeholder is already its title fallback (`inputTitle`), so only the role is left.
            title = (isInput ? role : subrole ?? role).replacingOccurrences(of: "AX", with: "")
        }

        let frame = AX.frame(preloaded: attributes)
        guard frame.width >= minimumSide, frame.height >= minimumSide else { return .failure(.tooSmall) }

        return .success(element(axElement, title: title, role: role, frame: frame, aliases: aliases, isWebContent: isWebContent, children: children))
    }

    /// Builds a `UIElement` and reads the AX facts it carries, so rendering and filtering never call AX.
    static func element(_ axElement: AXUIElement, title: String, role: String, frame: CGRect, aliases: [String] = [], isWebContent: Bool, children: [AXUIElement]) -> UIElement {
        let hasVisibleText = children.isEmpty
            // Web buttons/links without AX children are icon-only.
            ? !isWebContent || selfLabelledRoles.contains(role)
            : containsVisibleText(children, depth: 3)
        return UIElement(
            title: String(title.prefix(textLengthMax)),
            role: role,
            frame: frame,
            searchAliases: aliases.map { String($0.prefix(textLengthMax)) },
            axElement: axElement,
            isEditable: !nonTextRoles.contains(role) && AX.isSettable(axElement, kAXValueAttribute),
            hasVisibleText: hasVisibleText
        )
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
    private static func contentTitle(_ element: AXUIElement, children: [AXUIElement]) -> (String, [String]) {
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
