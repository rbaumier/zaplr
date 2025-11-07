import Foundation
import AppKit

/// Coordinates highlight rendering and element selection
/// Single responsibility: Decide when to create vs update highlights based on state
class HighlightCoordinator {
    private let renderer: HighlightRenderer

    // Track current state to diff changes
    private var currentResults: [SearchResult] = []
    private var currentSelectedIndex: Int = 0
    private var currentShortcutStartIndex: Int = 0
    private var isShowing: Bool = false

    init() {
        self.renderer = HighlightRenderer()
    }

    /// Single entry point: Update highlights based on current vs new state
    /// Automatically decides whether to create (full render) or update (style only)
    func update(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int, targetScreen: NSScreen?) {
        let timestamp = String(format: "%.3f", CFAbsoluteTimeGetCurrent().truncatingRemainder(dividingBy: 100))

        // Determine what changed
        let resultsChanged = !results.elementsEqual(currentResults) { $0.element.frame == $1.element.frame && $0.element.title == $1.element.title }
        let selectionChanged = selectedIndex != currentSelectedIndex
        let shortcutIndexChanged = shortcutStartIndex != currentShortcutStartIndex

        debugLog("[\(timestamp)] 🎯 HighlightCoordinator.update() - results: \(results.count), selectedIndex: \(selectedIndex)")
        debugLog("[\(timestamp)]    Changes: results=\(resultsChanged), selection=\(selectionChanged), shortcutIndex=\(shortcutIndexChanged)")

        if results.isEmpty {
            // No results → hide everything
            hide()
            return
        }

        if resultsChanged || shortcutIndexChanged || !isShowing {
            // Full render needed: results changed, shortcuts changed, or first time showing
            debugLog("[\(timestamp)]    → Full render (creating all layers)")
            let highlights = createHighlights(results: results, selectedIndex: selectedIndex, shortcutStartIndex: shortcutStartIndex)
            renderer.show(highlights: highlights, targetScreen: targetScreen)

            // Update state
            currentResults = results
            currentSelectedIndex = selectedIndex
            currentShortcutStartIndex = shortcutStartIndex
            isShowing = true
        } else if selectionChanged {
            // Only selection changed → fast update
            debugLog("[\(timestamp)]    → Selection only update (updating layer styles)")
            renderer.updateSelectionStyle(selectedIndex: selectedIndex)
            currentSelectedIndex = selectedIndex
        } else {
            debugLog("[\(timestamp)]    → No changes, skipping")
        }
    }

    /// Create highlights from results
    private func createHighlights(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int) -> [HighlightRenderer.Highlight] {
        var highlights: [HighlightRenderer.Highlight] = []

        debugLog("🎨 createHighlights() - selectedIndex: \(selectedIndex), shortcutStartIndex: \(shortcutStartIndex), results: \(results.count)")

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

            // Keyboard shortcuts (⌘1 to ⌘5) start from shortcutStartIndex
            let label: String
            if index >= shortcutStartIndex && index < shortcutStartIndex + 5 {
                let shortcutNumber = index - shortcutStartIndex + 1
                let shortcut = "⌘\(shortcutNumber)"
                label = "\(truncatedTitle) \(shortcut)"
            } else {
                label = truncatedTitle
            }

            let style = HighlightRenderer.styleForSelection(isSelected: isSelected)
            let (red, green, blue, lineWidth, fillAlpha) = (style.red, style.green, style.blue, style.lineWidth, style.fillAlpha)

            // TRACE: Log exactly what color is assigned to each element
            let colorName = (red == 0.0 && green > 0.7) ? "GREEN" : "YELLOW"
            debugLog("🎨   [\(index)] '\(truncatedTitle)' → isSelected=\(isSelected) → \(colorName) (RGB: \(red), \(green), \(blue)) (label: '\(label)')")

            highlights.append(HighlightRenderer.Highlight(
                frame: result.element.frame,
                red: red,
                green: green,
                blue: blue,
                alpha: 0.9,
                lineWidth: lineWidth,
                connectionStart: .zero,
                connectionEnd: .zero,
                label: label,
                fillAlpha: fillAlpha
            ))
        }

        return highlights
    }

    /// Hide highlights
    func hide() {
        debugLog("🎨 HighlightCoordinator.hide() called")
        renderer.hide()
        currentResults = []
        currentSelectedIndex = 0
        isShowing = false
        debugLog("   ✅ renderer.hide() completed")
    }

    /// Move cursor to element
    func moveCursorToElement(_ element: UIElement) {
        let centerPoint = CGPoint(
            x: element.frame.origin.x + element.frame.width / 2,
            y: element.frame.origin.y + element.frame.height / 2
        )
        CGWarpMouseCursorPosition(centerPoint)
        debugLog("🖱️ Cursor moved to: \(centerPoint)")
    }
}
