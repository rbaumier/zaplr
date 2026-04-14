import Foundation
import AppKit

/// Coordinates highlight rendering and element selection
/// Uses Rust state machine for state management
class HighlightCoordinator {
    private let renderer: HighlightRenderer
    private let stateMachine: StateMachine
    private var currentResults: [SearchResult] = []
    private var currentShortcutStartIndex: Int = 0

    init() {
        self.renderer = HighlightRenderer()
        self.stateMachine = StateMachine()
        debugLog("🌱 HighlightCoordinator.init - Created with stateMachine")
    }

    deinit {
        debugLog("💀 HighlightCoordinator.deinit - About to deallocate stateMachine")
    }

    /// Single entry point: Update highlights based on state machine diff
    func update(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int, targetScreen: NSScreen?) {
        debugLog("🔄 HighlightCoordinator.update() called: results.count=\(results.count), selectedIndex=\(selectedIndex)")
        if results.isEmpty {
            hide()
            return
        }

        // Convert SearchResult to StateElement
        let elements = results.map { result in
            StateElement(
                frame: result.element.frame,
                title: result.element.title,
                label: "" // Will be calculated by createHighlights
            )
        }

        // Store results and shortcutStartIndex BEFORE applyDiff (needed by createHighlights)
        currentResults = results
        currentShortcutStartIndex = shortcutStartIndex

        // Dispatch Show action to state machine
        let diff = stateMachine.dispatchShow(
            elements: elements,
            selectedIndex: selectedIndex,
            shortcutStartIndex: shortcutStartIndex
        )

        // Apply the diff
        applyDiff(diff, targetScreen: targetScreen)
    }

    /// Update selection — labels are stable, only colors change
    func updateSelection(selectedIndex: Int) {
        debugLog("📍 HighlightCoordinator.updateSelection: selectedIndex=\(selectedIndex)")
        let diff = stateMachine.dispatchSelectIndex(selectedIndex)
        applyDiff(diff, targetScreen: nil)
    }

    /// Determine if an element needs a label
    /// Labels are only shown for icons and elements without visible text
    func shouldShowLabel(for element: UIElement) -> Bool {
        // Always show label for images/graphics (icons)
        if element.hasAnyRole([.image, .graphic]) {
            return true
        }

        // If the title text doesn't fit inside the element's frame, the user
        // cannot read it from the element itself (icon-only buttons, codicons,
        // sr-only labels). Show a label regardless of AX tree shape — the
        // children-based heuristic below misclassifies these as "has visible text"
        // when Chromium exposes a sized AXStaticText for the icon glyph.
        let titleWidth = (element.title as NSString).size(
            withAttributes: [.font: NSFont.systemFont(ofSize: 13)]
        ).width
        if titleWidth > element.frame.width {
            return true
        }

        guard let axElement = element.axElement else { return false }

        // Check if element has AX children
        var childrenRef: AnyObject?
        guard AXUIElementCopyAttributeValue(axElement, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let children = childrenRef as? [AXUIElement], !children.isEmpty else {
            // Leaf element (no AX children):
            // Native elements render their own text → no label
            // Web inputs show placeholder/value → no label
            // Web buttons/links are likely icon-only (aria-hidden SVG removed from AX) → label
            if !element.isFromMainContent { return false }
            let inputRoles: [AXRole] = [.textField, .textArea, .searchField, .comboBox, .popUpButton, .checkBox, .radioButton]
            return !element.hasAnyRole(inputRoles)
        }

        // Non-leaf: check if any descendant has visible text
        return !containsVisibleText(children, maxDepth: 3)
    }

    /// Recursively check for visible text: AXStaticText with size > 2x2, or input fields with value
    private func containsVisibleText(_ elements: [AXUIElement], maxDepth: Int) -> Bool {
        guard maxDepth > 0 else { return false }

        for element in elements {
            var roleRef: AnyObject?
            guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef) == .success,
                  let role = roleRef as? String else { continue }

            // Visible static text (not sr-only which is typically 1x1 or 0x0)
            if role == AXRole.staticText.rawValue {
                var sizeRef: AnyObject?
                if AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
                   let sizeVal = sizeRef {
                    var size = CGSize.zero
                    if AXValueGetValue(sizeVal as! AXValue, .cgSize, &size),
                       size.width > 2, size.height > 2 {
                        return true
                    }
                }
            }

            // Input fields with non-empty value = visible text
            let inputRoles = [AXRole.textField.rawValue, AXRole.textArea.rawValue, AXRole.searchField.rawValue]
            if inputRoles.contains(role) {
                var valueRef: AnyObject?
                if AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &valueRef) == .success,
                   let value = valueRef as? String, !value.isEmpty {
                    return true
                }
            }

            // Recurse into child's children
            var subChildrenRef: AnyObject?
            if AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &subChildrenRef) == .success,
               let subChildren = subChildrenRef as? [AXUIElement], !subChildren.isEmpty {
                if containsVisibleText(subChildren, maxDepth: maxDepth - 1) {
                    return true
                }
            }
        }

        return false
    }

    /// Create highlights from results
    /// ⌘N labels are stable — assigned from shortcutStartIndex, NOT from selectedIndex
    func createHighlights(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int) -> [HighlightRenderer.Highlight] {
        // Pre-compute which indices get ⌘N labels: start from shortcutStartIndex (stable)
        var shortcutByIndex: [Int: Int] = [:]
        var shortcutCount = 0
        for index in shortcutStartIndex..<results.count {
            shortcutCount += 1
            if shortcutCount <= 5 {
                shortcutByIndex[index] = shortcutCount
            } else {
                break
            }
        }

        var highlights: [HighlightRenderer.Highlight] = []

        for (index, result) in results.enumerated() {
            var title = result.element.title
            let isSelected = index == selectedIndex

            // Remove https://www. or https:// prefix
            if title.hasPrefix("https://www.") {
                title = String(title.dropFirst("https://www.".count))
            } else if title.hasPrefix("https://") {
                title = String(title.dropFirst("https://".count))
            }

            // Truncate title to 10 characters max
            let truncatedTitle = title.count > 10 ? String(title.prefix(10)) : title

            // Label: ⌘N if this element has a shortcut, otherwise title for icon-only elements, otherwise nil
            let label: String?
            if let shortcutNumber = shortcutByIndex[index] {
                label = "\(truncatedTitle) ⌘\(shortcutNumber)"
            } else if shouldShowLabel(for: result.element) {
                label = truncatedTitle
            } else {
                label = nil
            }

            let style = HighlightRenderer.styleForSelection(isSelected: isSelected)
            let (red, green, blue, lineWidth, fillAlpha) = (style.red, style.green, style.blue, style.lineWidth, style.fillAlpha)

            highlights.append(HighlightRenderer.Highlight(
                frame: result.element.frame,
                red: red,
                green: green,
                blue: blue,
                alpha: 1.0,
                lineWidth: lineWidth,
                connectionStart: .zero,
                connectionEnd: .zero,
                label: label,
                fillAlpha: fillAlpha
            ))
        }

        return highlights
    }

    /// Apply state diff from state machine
    private func applyDiff(_ diff: StateDiff, targetScreen: NSScreen?) {
        #if DEBUG
        debugLog("applyDiff called from: \(Thread.callStackSymbols[1])")
        #endif
        debugLog("📍 applyDiff: diff=\(diff)")
        switch diff {
        case .fullRender:
            debugLog("   🔴 FULL RENDER triggered!")
            let highlights = createHighlights(
                results: currentResults,
                selectedIndex: stateMachine.selectedIndex,
                shortcutStartIndex: currentShortcutStartIndex
            )
            renderer.show(highlights: highlights, targetScreen: targetScreen)

        case .updateSelection(let oldIndex, let newIndex):
            debugLog("   → Calling renderer.updateSelectionStyle: old=\(oldIndex), new=\(newIndex)")
            renderer.updateSelectionStyle(oldIndex: oldIndex, newIndex: newIndex)

        case .hide:
            renderer.hide()
        }
    }

    /// Hide highlights
    func hide() {
        let diff = stateMachine.dispatchHide()
        applyDiff(diff, targetScreen: nil)
        currentResults = []
    }

    /// Move cursor to element
    func moveCursorToElement(_ element: UIElement) {
        let centerPoint = CGPoint(
            x: element.frame.origin.x + element.frame.width / 2,
            y: element.frame.origin.y + element.frame.height / 2
        )
        CGWarpMouseCursorPosition(centerPoint)

        debugLog("🖱️ moveCursorToElement: target=\(element.title), position=\(centerPoint)")
    }
}
