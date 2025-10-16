import AppKit

/// Simple highlight renderer using NSWindow overlays (fallback when Metal unavailable)
class SimpleHighlightRenderer {
    private var highlightWindows: [NSWindow] = []

    struct Highlight {
        let frame: CGRect
        let red: CGFloat
        let green: CGFloat
        let blue: CGFloat
        let alpha: CGFloat
        let lineWidth: CGFloat
        let label: String?  // Optional keyboard shortcut label
    }

    func show(highlights: [Highlight]) {
        // Remove old windows
        hide()

        print("🎨 SimpleHighlightRenderer showing \(highlights.count) highlights")

        for highlight in highlights {
            // Create window for border
            let window = createHighlightWindow(for: highlight)
            highlightWindows.append(window)
            window.orderFront(nil)

            // Create label window if needed
            if let label = highlight.label {
                let labelWindow = createLabelWindow(for: highlight, label: label)
                highlightWindows.append(labelWindow)
                labelWindow.orderFront(nil)
            }
        }
    }

    func hide() {
        for window in highlightWindows {
            window.orderOut(nil)
            window.close()
        }
        highlightWindows.removeAll()
    }

    private func createHighlightWindow(for highlight: Highlight) -> NSWindow {
        let window = NSWindow(
            contentRect: highlight.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) + 1)
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Create border view
        let borderView = BorderView(frame: NSRect(origin: .zero, size: highlight.frame.size))
        borderView.borderColor = NSColor(red: highlight.red, green: highlight.green, blue: highlight.blue, alpha: highlight.alpha)
        borderView.borderWidth = highlight.lineWidth
        window.contentView = borderView

        return window
    }

    private func createLabelWindow(for highlight: Highlight, label: String) -> NSWindow {
        // Position label in top-right corner of highlight
        let labelSize = CGSize(width: 60, height: 24)
        let labelOrigin = CGPoint(
            x: highlight.frame.maxX - labelSize.width - 4,
            y: highlight.frame.maxY - labelSize.height - 4
        )
        let labelFrame = CGRect(origin: labelOrigin, size: labelSize)

        let window = NSWindow(
            contentRect: labelFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) + 2)
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Create label view
        let labelView = NSTextField(frame: NSRect(origin: .zero, size: labelSize))
        labelView.stringValue = label
        labelView.alignment = .center
        labelView.textColor = .white
        // Use NSColor(red:green:blue:alpha:) directly to avoid autoreleased object
        labelView.backgroundColor = NSColor(red: 0, green: 0, blue: 0, alpha: 0.8)
        labelView.font = .systemFont(ofSize: 12, weight: .bold)
        labelView.isBordered = false
        labelView.isEditable = false
        labelView.isSelectable = false
        labelView.wantsLayer = true
        labelView.layer?.cornerRadius = 4

        window.contentView = labelView

        return window
    }
}

/// Custom view for drawing border
class BorderView: NSView {
    var borderColor: NSColor = .yellow
    var borderWidth: CGFloat = 3.0

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let context = NSGraphicsContext.current?.cgContext else { return }

        context.setStrokeColor(borderColor.cgColor)
        context.setLineWidth(borderWidth)
        context.stroke(bounds.insetBy(dx: borderWidth / 2, dy: borderWidth / 2))
    }
}
