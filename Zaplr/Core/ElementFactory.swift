import ApplicationServices

/// Turns an AX node into a targetable `UIElement`, or rejects it.
enum ElementFactory {
    private static let windowControlSubroles: Set<String> = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]
    private static let listMarkerCharacters: Set<Character> = ["•", "◦", "▪", "▫", "▸", "▹", "‣", "⁃", "◾", "◽", "■", "□", "●", "○"]
    /// Controls worth a target even without any text: they get their role description as title.
    private static let kindsKeptWithoutText: Set<ElementKind> = [.link, .button, .textInput, .toggle, .popUp]
    /// Leaves that render their own text (inputs showing their value, native controls): their box needs no label.
    private static let selfLabelledKinds: Set<ElementKind> = [.textInput, .toggle, .popUp]
    private static let minimumSide: CGFloat = 5
    /// Bounds the fuzzy search cost: a text area's whole contents would otherwise become an alias.
    private static let textLengthMax = 200
    /// Bounds the fuzzy search cost: a card wrapping many texts would otherwise add one alias per text.
    private static let aliasCountMax = 8
    /// Descendant and sibling reads per element (each costs IPC) for its title, aliases and visible text.
    private static let nodeBudget = 100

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
    /// Its descendant reads stop at `deadline`.
    static func make(from axElement: AXUIElement, attributes: [String: AnyObject], isWebContent: Bool, deadline: Date) -> Result<UIElement, Rejection> {
        guard let role = attributes[kAXRoleAttribute] as? String else { return .failure(.excluded) }
        let subrole = attributes[kAXSubroleAttribute] as? String

        // SECURITY: never expose password fields.
        if subrole == "AXSecureTextField" { return .failure(.excluded) }
        if let subrole, windowControlSubroles.contains(subrole) { return .failure(.excluded) }
        if role == "AXListMarker" { return .failure(.excluded) }
        if attributes[kAXHiddenAttribute] as? Bool == true { return .failure(.excluded) }

        let kind = ElementKind(role: role, subrole: subrole, isValueSettable: AX.isSettable(axElement, kAXValueAttribute))
        let children = attributes[kAXChildrenAttribute] as? [AXUIElement] ?? []
        var budget = NodeBudget(nodes: nodeBudget, deadline: deadline)
        var (title, aliases) = kind == .textInput
            ? inputTitle(axElement, budget: &budget)
            : contentTitle(axElement, children: children, budget: &budget)

        if role == "AXStaticText", title.count == 1, let character = title.first, listMarkerCharacters.contains(character) {
            return .failure(.excluded)
        }

        if title.isEmpty {
            guard kindsKeptWithoutText.contains(kind) else { return .failure(.excluded) }
            // An input's placeholder is already its title fallback (`inputTitle`), so only the role is left.
            title = AX.text(axElement, kAXRoleDescriptionAttribute) ?? role.replacingOccurrences(of: "AX", with: "")
        }

        let frame = AX.frame(preloaded: attributes)
        guard frame.width >= minimumSide, frame.height >= minimumSide else { return .failure(.tooSmall) }

        let hasVisibleText = children.isEmpty
            // Web buttons/links without AX children are icon-only.
            ? !isWebContent || selfLabelledKinds.contains(kind)
            : containsVisibleText(children, depth: 3, budget: &budget)
        return .success(UIElement(
            title: String(title.prefix(textLengthMax)),
            role: role,
            kind: kind,
            frame: frame,
            searchAliases: aliases.prefix(aliasCountMax).map { String($0.prefix(textLengthMax)) },
            axElement: axElement,
            isWebContent: isWebContent,
            hasVisibleText: hasVisibleText
        ))
    }

    /// Static text larger than 2×2 (sr-only text is 0×0 or 1×1), or a text input with a value.
    private static func containsVisibleText(_ elements: [AXUIElement], depth: Int, budget: inout NodeBudget) -> Bool {
        guard depth > 0 else { return false }
        for element in elements {
            guard budget.spend() else { return false }
            let role = AX.role(element) ?? ""
            if role == "AXStaticText" {
                let size = AX.frame(element).size
                if size.width > 2, size.height > 2 { return true }
            }
            if ElementKind(role: role, subrole: nil, isValueSettable: false) == .textInput,
               AX.string(element, kAXValueAttribute)?.isEmpty == false {
                return true
            }
            if containsVisibleText(AX.children(element), depth: depth - 1, budget: &budget) { return true }
        }
        return false
    }

    /// Inputs: label sibling → title → aria-label → placeholder. Aliases: unused placeholder + current value.
    private static func inputTitle(_ element: AXUIElement, budget: inout NodeBudget) -> (String, [String]) {
        let placeholder = AX.text(element, kAXPlaceholderValueAttribute)
        let title = labelSibling(of: element, budget: &budget)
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
    private static func contentTitle(_ element: AXUIElement, children: [AXUIElement], budget: inout NodeBudget) -> (String, [String]) {
        if let (title, attribute) = firstText(of: element) {
            // aria-label/help/value can differ from the visible text: make the visible text searchable too.
            let aliases = attribute == kAXTitleAttribute ? [] : staticTexts(in: children, depth: 10, budget: &budget).filter { $0 != title }
            return (title, aliases)
        }
        // Icon links (e.g. HN upvote) carry their text on a child.
        for child in children {
            guard budget.spend() else { return ("", []) }
            if let (title, _) = firstText(of: child) { return (title, []) }
        }
        // <div> buttons with nested <span> text nodes.
        return (staticTexts(in: children, depth: 5, budget: &budget).joined(separator: " "), [])
    }

    private static func firstText(of element: AXUIElement) -> (String, String)? {
        contentAttributes.lazy.compactMap { attribute in AX.text(element, attribute).map { ($0, attribute) } }.first
    }

    private static func staticTexts(in elements: [AXUIElement], depth: Int, budget: inout NodeBudget) -> [String] {
        guard depth > 0 else { return [] }
        var texts: [String] = []
        for element in elements {
            guard budget.spend() else { break }
            if let text = staticText(element) {
                texts.append(text)
            } else {
                texts += staticTexts(in: AX.children(element), depth: depth - 1, budget: &budget)
            }
        }
        return texts
    }

    private static func staticText(_ element: AXUIElement) -> String? {
        guard let role = AX.role(element), role == "AXStaticText" || role == "AXLabel" else { return nil }
        return AX.text(element, kAXValueAttribute)
    }

    /// `<label>Text</label><input>`: the previous sibling's text (or a group's first text), else any sibling text.
    private static func labelSibling(of element: AXUIElement, budget: inout NodeBudget) -> String? {
        guard let parent = AX.parent(element) else { return nil }
        let siblings = AX.children(parent)
        guard let index = siblings.firstIndex(where: { CFEqual($0, element) }) else { return nil }

        if index > 0 {
            let previous = siblings[index - 1]
            if let text = staticText(previous) { return text }
            if AX.role(previous) == "AXGroup", let text = firstStaticText(in: AX.children(previous), budget: &budget) { return text }
        }
        return firstStaticText(in: siblings.filter { !CFEqual($0, element) }, budget: &budget)
    }

    private static func firstStaticText(in elements: [AXUIElement], budget: inout NodeBudget) -> String? {
        for element in elements {
            guard budget.spend() else { return nil }
            if let text = staticText(element) { return text }
        }
        return nil
    }
}
