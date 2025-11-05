import Foundation
import AppKit

/// Coordinates highlight rendering and element selection
class HighlightCoordinator {
    private let renderer: HighlightRenderer

    var selectedIndex: Int = 0

    init() {
        self.renderer = HighlightRenderer()
    }

    /// Update highlights for current results
    func updateHighlights(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int, targetScreen: NSScreen?) {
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

        if highlights.isEmpty {
            renderer.hide()
        } else {
            renderer.show(highlights: highlights, targetScreen: targetScreen)
        }
    }

    /// Update selection style only (no re-render)
    func updateSelectionStyle(selectedIndex: Int) {
        renderer.updateSelectionStyle(selectedIndex: selectedIndex)
    }

    /// Hide highlights
    func hide() {
        debugLog("🎨 HighlightCoordinator.hide() called")
        renderer.hide()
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
