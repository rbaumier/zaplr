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
    /// ⌘N labels are stable — assigned from shortcutStartIndex, NOT from selectedIndex
    func createHighlights(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int) -> [HighlightRenderer.Highlight] {
        // Pre-compute which indices get ⌘N labels: start from shortcutStartIndex (stable)
        var shortcutByIndex: [Int: Int] = [:]
        var shortcutCount = 0
        for index in shortcutStartIndex..<results.count {
            let element = results[index].element
            if !element.isStaticText {
                shortcutCount += 1
                if shortcutCount <= 5 {
                    shortcutByIndex[index] = shortcutCount
                } else {
                    break
                }
            }
        }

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

            // Label: ⌘N if this element has a shortcut, otherwise title for icon-only elements, otherwise nil
            let label: String?
            if let shortcutNumber = shortcutByIndex[index] {
                label = "\(truncatedTitle) ⌘\(shortcutNumber)"
            } else if shouldShowLabel(for: result.element) {
                label = truncatedTitle
            } else {
                label = nil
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
