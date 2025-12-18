import Foundation
import AppKit

/// Coordinates highlight rendering and element selection
/// Uses Rust state machine for state management
class HighlightCoordinator {
    private let renderer: HighlightRenderer
    private let stateMachine: StateMachine
    private var currentResults: [SearchResult] = []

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

        // Store results BEFORE applyDiff (needed by createHighlights)
        currentResults = results

        // Dispatch Show action to state machine
        let diff = stateMachine.dispatchShow(
            elements: elements,
            selectedIndex: selectedIndex,
            shortcutStartIndex: shortcutStartIndex
        )

        // Apply the diff
        applyDiff(diff, targetScreen: targetScreen)
    }

    /// Update selection without re-rendering elements
    func updateSelection(selectedIndex: Int) {
        debugLog("📍 HighlightCoordinator.updateSelection: selectedIndex=\(selectedIndex)")
        let diff = stateMachine.dispatchSelectIndex(selectedIndex)
        debugLog("   StateDiff returned: \(diff)")
        applyDiff(diff, targetScreen: nil)
    }

    /// Determine if an element needs a label
    /// Labels are only shown for icons and elements without visible text
    private func shouldShowLabel(for element: UIElement) -> Bool {
        // Never show label for static text (text is already visible)
        if element.isStaticText {
            return false
        }

        // Always show label for images/graphics (icons)
        if element.hasAnyRole([.image, .graphic]) {
            return true
        }

        // For links/buttons/checkboxes/popups: show label only if NO visible text (icon-only)
        // Example: upvote arrow has title="upvote" but no StaticText child
        // Example: theme switch has role="switch" (AXCheckBox) with title but no visible text
        // Example: Gmail settings icon has role="popUpButton" with aria-label but only SVG child
        if element.hasAnyRole([.link, .button, .checkBox, .popUpButton, .menuItem]) {
            return !element.hasStaticTextChild()
        }

        // Default: no label (prefer minimal visual noise)
        return false
    }

    /// Create highlights from results
    private func createHighlights(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int) -> [HighlightRenderer.Highlight] {
        var highlights: [HighlightRenderer.Highlight] = []

        for (index, result) in results.enumerated() {
            var title = result.element.title
            let isSelected = index == selectedIndex

            // Static text: invisible unless selected
            if result.element.isStaticText {
                let style = HighlightRenderer.styleForSelection(isSelected: isSelected, isStaticText: true)
                highlights.append(HighlightRenderer.Highlight(
                    frame: result.element.frame,
                    red: style.red,
                    green: style.green,
                    blue: style.blue,
                    alpha: isSelected ? 1.0 : 0.0,  // Visible only when selected
                    lineWidth: style.lineWidth,
                    connectionStart: .zero,
                    connectionEnd: .zero,
                    label: nil,
                    fillAlpha: style.fillAlpha,
                    isStaticText: true
                ))
                continue
            }

            // Remove https://www. or https:// prefix
            if title.hasPrefix("https://www.") {
                title = String(title.dropFirst("https://www.".count))
            } else if title.hasPrefix("https://") {
                title = String(title.dropFirst("https://".count))
            }

            // Truncate title to 10 characters max
            let truncatedTitle = title.count > 10 ? String(title.prefix(10)) : title

            // Determine if element needs a label
            let needsLabel = shouldShowLabel(for: result.element)

            // Keyboard shortcuts (⌘1 to ⌘5) start from shortcutStartIndex
            let label: String?
            if !needsLabel {
                label = nil  // No label needed
            } else if index >= shortcutStartIndex && index < shortcutStartIndex + 5 {
                let shortcutNumber = index - shortcutStartIndex + 1
                let shortcut = "⌘\(shortcutNumber)"
                label = "\(truncatedTitle) \(shortcut)"
            } else {
                label = truncatedTitle
            }

            let style = HighlightRenderer.styleForSelection(isSelected: isSelected, isStaticText: result.element.isStaticText)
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
                fillAlpha: fillAlpha,
                isStaticText: result.element.isStaticText
            ))
        }

        return highlights
    }

    /// Apply state diff from state machine
    private func applyDiff(_ diff: StateDiff, targetScreen: NSScreen?) {
        debugLog("📍 applyDiff called from: \(Thread.callStackSymbols[1])")
        debugLog("📍 applyDiff: diff=\(diff)")
        switch diff {
        case .fullRender:
            debugLog("   🔴 FULL RENDER triggered!")
            let highlights = createHighlights(
                results: currentResults,
                selectedIndex: stateMachine.selectedIndex,
                shortcutStartIndex: stateMachine.shortcutStartIndex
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
        // Use labelFrame if available, otherwise use icon frame
        let targetFrame = element.labelFrame ?? element.frame

        let centerPoint = CGPoint(
            x: targetFrame.origin.x + targetFrame.width / 2,
            y: targetFrame.origin.y + targetFrame.height / 2
        )
        CGWarpMouseCursorPosition(centerPoint)

        debugLog("🖱️ moveCursorToElement: target=\(element.title), usingLabel=\(element.labelFrame != nil), position=\(centerPoint)")
    }
}
