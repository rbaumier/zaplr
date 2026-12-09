import AppKit

/// Click-through window covering one screen's visible frame (below the menu bar, above the Dock), drawing a box per element and its label.
/// Boxes appear synchronously; label placement runs off the main thread in Rust, then labels are added.
@MainActor
final class HighlightOverlay {
    private static let selectedColor = NSColor(red: 0, green: 0.788, blue: 0.318, alpha: 1)
    private static let unselectedColor = NSColor(red: 0.941, green: 0.694, blue: 0, alpha: 1)
    nonisolated(unsafe) private static let labelFont = NSFont.boldSystemFont(ofSize: 12)

    private let window: NSWindow
    private var boxes: [CAShapeLayer] = []
    private var labelLayers: [Int: CATextLayer] = [:]
    private var arrowLayers: [CALayer] = []
    /// Element frames local to the window: origin at its top-left, y down.
    private var frames: [CGRect] = []
    private var selectedIndex = 0
    /// Bumped on every show/hide so late label placements for a previous show are dropped.
    private var generation = 0

    init() {
        window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        // Just below the search overlay (.floating).
        window.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue - 1)
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.contentView?.wantsLayer = true
    }

    /// Highlights `elements` (AX global frames) on `screen`, the first one selected.
    func show(_ elements: [UIElement], on screen: NSScreen?) {
        hide()
        guard !elements.isEmpty, let screen, let root = window.contentView?.layer else { return }
        // The menu bar and the Dock sit above this window: boxes and labels there would be hidden.
        window.setFrame(screen.visibleFrame, display: false)
        let primaryScreenHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        frames = elements.map { Self.screenLocal($0.frame, windowFrame: screen.visibleFrame, primaryScreenHeight: primaryScreenHeight) }
        let screenHeight = window.frame.height
        boxes = frames.map { frame in
            let box = CAShapeLayer()
            box.path = CGPath(rect: CGRect(x: frame.minX, y: screenHeight - frame.maxY, width: frame.width, height: frame.height), transform: nil)
            box.lineWidth = 1
            root.addSublayer(box)
            return box
        }
        restyle(boxes.indices)
        window.orderFront(nil)
        addLabels(for: elements, screenSize: window.frame.size)
    }

    func select(_ index: Int) {
        guard frames.indices.contains(index), index != selectedIndex else { return }
        let previousFrame = frames[selectedIndex]
        selectedIndex = index
        // Only boxes on the previous or the new selected frame change: restyling thousands per arrow press shows.
        let changed = frames.indices.filter { frames[$0] == previousFrame || frames[$0] == frames[index] }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        restyle(changed)
        CATransaction.commit()
    }

    func hide() {
        generation += 1
        (boxes + arrowLayers + Array(labelLayers.values)).forEach { $0.removeFromSuperlayer() }
        boxes = []
        arrowLayers = []
        labelLayers = [:]
        frames = []
        selectedIndex = 0
        window.orderOut(nil)
    }

    private func color(at index: Int) -> NSColor {
        index == selectedIndex ? Self.selectedColor : Self.unselectedColor
    }

    private func restyle(_ indices: some Sequence<Int>) {
        let selectedFrame = frames[selectedIndex]
        for index in indices {
            let color = color(at: index)
            boxes[index].strokeColor = color.cgColor
            boxes[index].fillColor = color.withAlphaComponent(0.3).cgColor
            // A yellow box on the exact frame of the green one would hide it.
            boxes[index].isHidden = index != selectedIndex && frames[index] == selectedFrame
            labelLayers[index]?.backgroundColor = color.withAlphaComponent(0.8).cgColor
        }
    }

    /// AX global rect → rect relative to the top-left of `windowFrame` (AppKit global), y down.
    nonisolated static func screenLocal(_ rect: CGRect, windowFrame: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        let windowTopLeft = AX.flipped(windowFrame, primaryScreenHeight: primaryScreenHeight).origin
        return rect.offsetBy(dx: -windowTopLeft.x, dy: -windowTopLeft.y)
    }

    /// Texts are chosen and measured with the placement, off the main thread: the boxes do not wait for them.
    private func addLabels(for elements: [UIElement], screenSize: CGSize) {
        let frames = frames, currentGeneration = generation
        Task.detached(priority: .userInitiated) {
            let requests: [(index: Int, text: String, size: CGSize)] = HighlightLabels.labels(for: elements).enumerated().compactMap { index, text in
                guard let text else { return nil }
                let textSize = (text as NSString).size(withAttributes: [.font: Self.labelFont])
                let size = CGSize(width: textSize.width + 12, height: textSize.height + 2)
                let frame = frames[index]
                guard frame.width > 0, frame.height > 0, frame.midX.isFinite, frame.midY.isFinite else { return nil }
                return (index, text, size)
            }
            guard !requests.isEmpty else { return }
            let inputs = requests.map { (anchor: CGPoint(x: frames[$0.index].midX, y: frames[$0.index].midY), iconSize: frames[$0.index].size, labelSize: $0.size) }
            let positions = Rust.placeLabels(screenSize: screenSize, labels: inputs)
            await MainActor.run {
                guard self.generation == currentGeneration else { return }
                for (request, position) in zip(requests, positions) {
                    self.addLabel(request.text, index: request.index, size: request.size, at: position.point, withArrow: !position.isDefaultPosition, screenHeight: screenSize.height)
                }
            }
        }
    }

    private func addLabel(_ text: String, index: Int, size: CGSize, at point: CGPoint, withArrow: Bool, screenHeight: CGFloat) {
        guard let root = window.contentView?.layer else { return }
        let label = CATextLayer()
        label.frame = CGRect(x: point.x, y: screenHeight - point.y - size.height, width: size.width, height: size.height)
        label.string = text
        label.font = Self.labelFont
        label.fontSize = Self.labelFont.pointSize
        label.alignmentMode = .center
        label.foregroundColor = NSColor.black.cgColor
        label.backgroundColor = color(at: index).withAlphaComponent(0.8).cgColor
        label.contentsScale = window.backingScaleFactor
        if withArrow {
            let arrow = Self.arrow(from: label.frame, to: CGPoint(x: frames[index].midX, y: screenHeight - frames[index].midY), color: color(at: index))
            root.addSublayer(arrow)
            arrowLayers.append(arrow)
        }
        root.addSublayer(label)
        labelLayers[index] = label
    }

    /// Curved arrow from the label edge facing the target to the target center, with a 30° head.
    private static func arrow(from labelRect: CGRect, to target: CGPoint, color: NSColor) -> CAShapeLayer {
        let center = CGPoint(x: labelRect.midX, y: labelRect.midY)
        let dx = target.x - center.x, dy = target.y - center.y
        let start = abs(dx) > abs(dy)
            ? CGPoint(x: dx > 0 ? labelRect.maxX : labelRect.minX, y: center.y)
            : CGPoint(x: center.x, y: dy > 0 ? labelRect.maxY : labelRect.minY)

        let path = CGMutablePath()
        path.move(to: start)
        let layer = CAShapeLayer()
        layer.fillColor = nil
        let normal = CGPoint(x: -(target.y - start.y), y: target.x - start.x)
        let normalLength = hypot(normal.x, normal.y)
        // Label on top of its target: a straight line.
        guard normalLength > 0.001 else {
            path.addLine(to: target)
            layer.path = path
            layer.strokeColor = CGColor(red: 1, green: 1, blue: 1, alpha: 0.8)
            layer.lineWidth = 1.5
            return layer
        }

        let curveOffset: CGFloat = 20
        let control = CGPoint(x: (start.x + target.x) / 2 + normal.x / normalLength * curveOffset,
                              y: (start.y + target.y) / 2 + normal.y / normalLength * curveOffset)
        path.addQuadCurve(to: target, control: control)
        let angle = atan2(target.y - control.y, target.x - control.x)
        let headLength: CGFloat = 8
        for side in [-CGFloat.pi / 6, CGFloat.pi / 6] {
            path.move(to: CGPoint(x: target.x - headLength * cos(angle + side), y: target.y - headLength * sin(angle + side)))
            path.addLine(to: target)
        }
        layer.path = path
        layer.strokeColor = color.cgColor
        layer.lineWidth = 2
        layer.lineCap = .round
        layer.lineJoin = .round
        return layer
    }
}
