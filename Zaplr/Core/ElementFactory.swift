import ApplicationServices

/// Turns an AX node into a targetable `UIElement`, or rejects it.
nonisolated enum ElementFactory {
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
    /// AX reads (one IPC each) per element for its own texts, title and aliases; the visible-text check gets as many
    /// again, so a long title walk never reads as "no visible text".
    private static let readBudget = 100

    enum Rejection: Error {
        /// Smaller than `minimumSide`: an sr-only node whose visible parent may stand in for it.
        case tooSmall
        case excluded
        /// The extraction ran out of time while reading the node.
        case outOfTime
    }

    /// What the tree walk reads on every node, in one IPC.
    static let batchedAttributes = [
        kAXRoleAttribute, kAXSubroleAttribute, kAXChildrenAttribute, kAXPositionAttribute, kAXSizeAttribute, kAXHiddenAttribute,
    ]
    /// What the title, alias and visible-text walks read on each node they visit, in one IPC.
    private static let nodeAttributes = [
        kAXRoleAttribute, kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXValueAttribute, kAXSizeAttribute, kAXChildrenAttribute,
    ]
    /// The target's own texts, and whether it sits in editable content.
    static let ownAttributes = [
        kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXValueAttribute, kAXPlaceholderValueAttribute, kAXRoleDescriptionAttribute,
        "AXEditableAncestor",
    ]
    /// Everything `make` reads on the target itself, in one IPC. It includes a password field's value before `make`
    /// excludes the field; AppKit, WebKit and Chromium never expose that value in clear.
    static let targetAttributes = batchedAttributes + ownAttributes
    private static let contentAttributes = [kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute, kAXValueAttribute]

    /// `attributes` holds the `targetAttributes` of `axElement`; `isWebContent` means inside an AXWebArea.
    /// `visibleFrame` (nil: unknown) clips the element's frame. `siblings`: its parent's children when the caller
    /// has them (nil: read). Every AX read checks `deadline` first, so a hung target costs at most one messaging timeout past it.
    static func make(from axElement: AXUIElement, attributes: [String: AnyObject], isWebContent: Bool, visibleFrame: CGRect?, siblings: [AXUIElement]? = nil, deadline: Date) -> Result<UIElement, Rejection> {
        guard let role = attributes[kAXRoleAttribute] as? String else { return .failure(.excluded) }
        let subrole = attributes[kAXSubroleAttribute] as? String

        // SECURITY: never expose password fields.
        if subrole == "AXSecureTextField" { return .failure(.excluded) }
        if role == "AXListMarker" { return .failure(.excluded) }
        if attributes[kAXHiddenAttribute] as? Bool == true { return .failure(.excluded) }

        var walk = Walk(budget: NodeBudget(nodes: readBudget, deadline: deadline))
        let kind = ElementKind(
            role: role,
            subrole: subrole,
            isValueSettable: walk.budget.spend() && AX.isSettable(axElement, kAXValueAttribute),
            isInEditableContent: attributes["AXEditableAncestor"] != nil
        )
        guard !ElementExtractor.isOutOfTime(deadline) else { return .failure(.outOfTime) }
        let children = attributes[kAXChildrenAttribute] as? [AXUIElement] ?? []
        var (title, aliases) = kind == .textInput
            ? inputTitle(axElement, own: attributes, siblings: siblings, walk: &walk)
            : contentTitle(own: attributes, children: children, walk: &walk)

        if role == "AXStaticText", title.count == 1, let character = title.first, listMarkerCharacters.contains(character) {
            return .failure(.excluded)
        }

        if title.isEmpty {
            guard kindsKeptWithoutText.contains(kind) else { return .failure(.excluded) }
            // An input's placeholder is already its title fallback (`inputTitle`), so only the role is left.
            title = AX.text(preloaded: attributes, kAXRoleDescriptionAttribute) ?? role.replacingOccurrences(of: "AX", with: "")
        }

        let fullFrame = AX.frame(preloaded: attributes)
        guard fullFrame.width >= minimumSide, fullFrame.height >= minimumSide else { return .failure(.tooSmall) }
        // Scrolled out or behind an edge (the intersection is then null, of size zero): no parent stands in.
        let frame = visibleFrame.map(fullFrame.intersection) ?? fullFrame
        guard frame.width >= minimumSide, frame.height >= minimumSide else { return .failure(.excluded) }

        // A fresh budget, but the nodes the title walk read are not read again.
        walk.budget = NodeBudget(nodes: readBudget, deadline: deadline)
        let hasVisibleText = children.isEmpty
            // Web buttons/links without AX children are icon-only.
            ? !isWebContent || selfLabelledKinds.contains(kind)
            : containsVisibleText(children, depth: 3, walk: &walk)
        // A read skipped past the deadline reads as absent: the element may be misclassified or mislabelled.
        guard !ElementExtractor.isOutOfTime(deadline) else { return .failure(.outOfTime) }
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

    /// One element's walks: their read budget, and the nodes already read (the title and visible-text walks visit the same children).
    private struct Walk {
        var budget: NodeBudget
        var nodes: [AXUIElement: [String: AnyObject]] = [:]
    }

    /// `nodeAttributes` of `element`, or nil once the walk must stop. A node already read costs budget but no IPC.
    private static func read(_ element: AXUIElement, walk: inout Walk) -> [String: AnyObject]? {
        guard walk.budget.spend() else { return nil }
        if let node = walk.nodes[element] { return node }
        let node = AX.attributes(element, nodeAttributes)
        walk.nodes[element] = node
        return node
    }

    private static func children(of node: [String: AnyObject]) -> [AXUIElement] {
        node[kAXChildrenAttribute] as? [AXUIElement] ?? []
    }

    /// Static text larger than 2×2 (sr-only text is 0×0 or 1×1), or a text input with a value.
    private static func containsVisibleText(_ elements: [AXUIElement], depth: Int, walk: inout Walk) -> Bool {
        guard depth > 0 else { return false }
        for element in elements {
            guard let node = read(element, walk: &walk) else { return false }
            let role = node[kAXRoleAttribute] as? String ?? ""
            if role == "AXStaticText" {
                let size = AX.frame(preloaded: node).size
                if size.width > 2, size.height > 2 { return true }
            }
            if ElementKind(role: role, subrole: nil, isValueSettable: false, isInEditableContent: false) == .textInput,
               (node[kAXValueAttribute] as? String)?.isEmpty == false {
                return true
            }
            if containsVisibleText(children(of: node), depth: depth - 1, walk: &walk) { return true }
        }
        return false
    }

    /// Inputs: label sibling → title → aria-label → placeholder. Aliases: unused placeholder + current value.
    private static func inputTitle(_ element: AXUIElement, own: [String: AnyObject], siblings: [AXUIElement]?, walk: inout Walk) -> (String, [String]) {
        let placeholder = AX.text(preloaded: own, kAXPlaceholderValueAttribute)
        let title = labelSibling(of: element, siblings: siblings, walk: &walk)
            ?? AX.text(preloaded: own, kAXTitleAttribute)
            ?? AX.text(preloaded: own, kAXDescriptionAttribute)
            ?? placeholder
            ?? ""
        var aliases: [String] = []
        if let placeholder, title != placeholder { aliases.append(placeholder) }
        if let value = AX.text(preloaded: own, kAXValueAttribute) { aliases.append(value) }
        return (title, aliases)
    }

    /// Non-inputs: title → desc → help → value, then the same on children, then descendant static texts.
    private static func contentTitle(own: [String: AnyObject], children: [AXUIElement], walk: inout Walk) -> (String, [String]) {
        if let (title, attribute) = firstText(of: own) {
            // aria-label/help/value can differ from the visible text: make the visible text searchable too.
            let aliases = attribute == kAXTitleAttribute ? [] : staticTexts(in: children, depth: 10, walk: &walk).filter { $0 != title }
            return (title, aliases)
        }
        // Icon links (e.g. HN upvote) carry their text on a child.
        for child in children {
            guard let node = read(child, walk: &walk) else { return ("", []) }
            if let (title, _) = firstText(of: node) { return (title, []) }
        }
        // <div> buttons with nested <span> text nodes.
        return (staticTexts(in: children, depth: 5, walk: &walk).joined(separator: " "), [])
    }

    private static func firstText(of node: [String: AnyObject]) -> (String, String)? {
        contentAttributes.lazy.compactMap { attribute in AX.text(preloaded: node, attribute).map { ($0, attribute) } }.first
    }

    private static func staticTexts(in elements: [AXUIElement], depth: Int, walk: inout Walk) -> [String] {
        guard depth > 0 else { return [] }
        var texts: [String] = []
        for element in elements {
            guard let node = read(element, walk: &walk) else { break }
            if let text = staticText(node) {
                texts.append(text)
            } else {
                texts += staticTexts(in: children(of: node), depth: depth - 1, walk: &walk)
            }
        }
        return texts
    }

    private static func staticText(_ node: [String: AnyObject]) -> String? {
        guard let role = node[kAXRoleAttribute] as? String, role == "AXStaticText" || role == "AXLabel" else { return nil }
        return AX.text(preloaded: node, kAXValueAttribute)
    }

    /// `<label>Text</label><input>`: the previous sibling's text (or a group's first text), else any sibling text.
    private static func labelSibling(of element: AXUIElement, siblings: [AXUIElement]?, walk: inout Walk) -> String? {
        guard let siblings = siblings ?? parentChildren(of: element, walk: &walk) else { return nil }
        guard let index = siblings.firstIndex(where: { CFEqual($0, element) }) else { return nil }

        if index > 0, let previous = read(siblings[index - 1], walk: &walk) {
            if let text = staticText(previous) { return text }
            if previous[kAXRoleAttribute] as? String == "AXGroup", let text = firstStaticText(in: children(of: previous), walk: &walk) { return text }
        }
        return firstStaticText(in: siblings.filter { !CFEqual($0, element) }, walk: &walk)
    }

    private static func parentChildren(of element: AXUIElement, walk: inout Walk) -> [AXUIElement]? {
        guard walk.budget.spend(), let parent = AX.parent(element), let parentNode = read(parent, walk: &walk) else { return nil }
        return children(of: parentNode)
    }

    private static func firstStaticText(in elements: [AXUIElement], walk: inout Walk) -> String? {
        for element in elements {
            guard let node = read(element, walk: &walk) else { return nil }
            if let text = staticText(node) { return text }
        }
        return nil
    }
}
