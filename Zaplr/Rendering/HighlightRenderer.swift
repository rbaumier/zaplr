import Metal
import MetalKit
import AppKit

class HighlightRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let pipelineState: MTLRenderPipelineState?

    private var highlightWindow: NSWindow?
    private var metalView: MTKView?

    // Structure to group all layers for a single highlight
    struct HighlightLayers {
        var textLayer: CATextLayer?
        var arrowLayer: CAShapeLayer?
    }
    private var highlightLayers: [HighlightLayers] = []  // Index matches highlights array

    // Helper struct to pass highlights with their global index
    struct HighlightWithIndex {
        let highlight: Highlight
        let globalIndex: Int
    }

    private var highlights: [Highlight] = []
    private var lastFrameTime: CFAbsoluteTime = 0
    private var frameCount = 0
    private var isEnabled: Bool = false

    /// Whether animations should be used (respects system Reduce Motion preference)
    private var shouldAnimate: Bool {
        !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    // WARNING: Duplicates OverlayWindow.selectedIndex
    // TODO: Remove when Rust StateMachine becomes single source of truth
    private var currentSelectedIndex: Int = 0

    // Generation counter to cancel stale async label tasks
    private var renderGeneration: UInt64 = 0

    // Track which highlights need redrawing (differential rendering)
    private var dirtyHighlightIndices: Set<Int> = []

    // Centralized style logic - single source of truth
    static func styleForSelection(isSelected: Bool, isStaticText: Bool = false) -> (red: CGFloat, green: CGFloat, blue: CGFloat, lineWidth: CGFloat, fillAlpha: CGFloat) {
        if isSelected {
            return (0.0, 0.788, 0.318, 4.0, 1.0)  // Green
        } else if isStaticText {
            return (0.0, 0.478, 1.0, 4.0, 0.0)  // Blue for static text
        } else {
            return (0.941, 0.694, 0.0, 4.0, 1.0)  // Yellow for interactive elements
        }
    }

    /// Mark specific highlights as needing redraw
    private func markDirty(indices: [Int]) {
        for index in indices {
            guard index >= 0 && index < highlights.count else { continue }
            dirtyHighlightIndices.insert(index)
        }
    }

    /// Clear all dirty markers
    private func clearDirty() {
        dirtyHighlightIndices.removeAll()
    }

    // OPTIMIZATION: Buffer pool to avoid allocating new buffers every frame (2-3ms improvement)
    // TODO: Profile to verify this optimization is still needed. Consider removing if not measurably faster.
    // Adds 35 lines of complexity for minimal gain. May be premature optimization.
    // To test: Comment out pooling, use device.makeBuffer() directly, measure with Instruments
    private var vertexBufferPool: [MTLBuffer] = []
    private let maxBuffersInPool = 20
    private var currentBufferIndex = 0

    struct Highlight {
        let frame: CGRect
        let red: CGFloat
        let green: CGFloat
        let blue: CGFloat
        let alpha: CGFloat
        let lineWidth: CGFloat
        let connectionStart: CGPoint
        let connectionEnd: CGPoint
        let label: String?  // Keyboard shortcut label (e.g., "⌘1")
        let fillAlpha: CGFloat  // Background fill alpha (0.0 = no fill, >0.0 = semi-transparent fill)
        let isStaticText: Bool  // True if element is static text

        /// Create a new Highlight with updated selection style
        func withSelectionStyle(red: CGFloat, green: CGFloat, blue: CGFloat, lineWidth: CGFloat, fillAlpha: CGFloat, alpha: CGFloat) -> Highlight {
            Highlight(
                frame: self.frame,
                red: red,
                green: green,
                blue: blue,
                alpha: alpha,
                lineWidth: lineWidth,
                connectionStart: self.connectionStart,
                connectionEnd: self.connectionEnd,
                label: self.label,
                fillAlpha: fillAlpha,
                isStaticText: self.isStaticText
            )
        }
    }

    override init() {

        // Initialize Metal within an autorelease pool to ensure proper cleanup
        var tempDevice: MTLDevice? = nil
        var tempCommandQueue: MTLCommandQueue? = nil
        var tempPipelineState: MTLRenderPipelineState? = nil
        var tempIsEnabled = false

        autoreleasepool {
            // Step 1: Check if Metal device is available
            guard let device = MTLCreateSystemDefaultDevice() else {
                return
            }
            tempDevice = device

            // Step 2: Create command queue
            guard let commandQueue = device.makeCommandQueue() else {
                return
            }
            tempCommandQueue = commandQueue

            // Step 3: Load shader library
            guard let library = device.makeDefaultLibrary() else {
                return
            }

            // Step 4: Load vertex function
            guard let vertexFunction = library.makeFunction(name: "vertex_main") else {
                return
            }

            // Step 5: Load fragment function
            guard let fragmentFunction = library.makeFunction(name: "fragment_main") else {
                return
            }

            // Step 6: Create pipeline with vertex descriptor
            let pipelineDescriptor = MTLRenderPipelineDescriptor()
            pipelineDescriptor.vertexFunction = vertexFunction
            pipelineDescriptor.fragmentFunction = fragmentFunction
            pipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

            // Configure vertex descriptor to match Shaders.metal VertexIn struct
            let vertexDescriptor = MTLVertexDescriptor()

            // Attribute 0: position (float2) at offset 0
            vertexDescriptor.attributes[0].format = .float2
            vertexDescriptor.attributes[0].offset = 0
            vertexDescriptor.attributes[0].bufferIndex = 0

            // Attribute 1: color (float4) at offset 8 (2 floats * 4 bytes)
            vertexDescriptor.attributes[1].format = .float4
            vertexDescriptor.attributes[1].offset = 8
            vertexDescriptor.attributes[1].bufferIndex = 0

            // Layout: interleaved position and color (stride = 24 bytes = 6 floats)
            vertexDescriptor.layouts[0].stride = 24  // sizeof(float) * 6
            vertexDescriptor.layouts[0].stepRate = 1
            vertexDescriptor.layouts[0].stepFunction = .perVertex

            pipelineDescriptor.vertexDescriptor = vertexDescriptor

            // Enable blending for transparency
            pipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
            pipelineDescriptor.colorAttachments[0].rgbBlendOperation = .add
            pipelineDescriptor.colorAttachments[0].alphaBlendOperation = .add
            pipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
            pipelineDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
            pipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
            pipelineDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

            do {
                tempPipelineState = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
                tempIsEnabled = true
            } catch {
                print("❌ HighlightRenderer: Failed to create Metal pipeline - \(error)")
                print("   Highlights will be disabled. Check Metal support on this device.")
            }
        } // End of autoreleasepool

        // Assign values after autoreleasepool closes
        self.device = tempDevice
        self.commandQueue = tempCommandQueue
        self.pipelineState = tempPipelineState
        self.isEnabled = tempIsEnabled

        super.init()

        if isEnabled, let dev = self.device {
            setupWindow(device: dev)
        } else {
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func screenParametersDidChange(_ notification: Notification) {
        guard let screen = NSScreen.main else { return }
        let frame = screen.frame
        highlightWindow?.setFrame(frame, display: true)
        metalView?.frame = CGRect(origin: .zero, size: frame.size)
    }

    private func setupWindow(device: MTLDevice) {
        guard let screen = NSScreen.main else { return }

        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = NSColor(red: 0, green: 0, blue: 0, alpha: 0)  // .clear can be autoreleased
        // Set to .floating - 1 to appear BELOW overlay window
        // Overlay is at .floating (level 3), highlights at level 2
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) - 1)
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Set accessibility identifier for testing (don't hide from AX API)
        window.setAccessibilityIdentifier("highlight_window")
        window.setAccessibilityLabel("Element highlight")
        window.setAccessibilityValue("false")  // Initially hidden

        let metalView = MTKView(frame: screen.frame, device: device)
        metalView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        metalView.layer?.isOpaque = false
        metalView.framebufferOnly = false
        metalView.delegate = self

        // IMPORTANT: Disable continuous rendering - only draw when setNeedsDisplay is called
        // This prevents 60fps redraw and only redraws when selection changes
        metalView.enableSetNeedsDisplay = true
        metalView.isPaused = true

        window.contentView = metalView

        self.highlightWindow = window
        self.metalView = metalView

    }

    // MARK: - Validation Helpers

    /// Validates CGFloat values are finite and non-zero
    func isValidSize(_ value: CGFloat) -> Bool {
        return value.isFinite && value > 0
    }

    /// Validates point coordinates are finite
    func isValidPosition(_ point: CGPoint) -> Bool {
        return point.x.isFinite && point.y.isFinite
    }

    // MARK: - Label Rendering

    private func calculateLabelSize(for labelText: String) -> CGSize {
        let label = labelText
        let fontSize: CGFloat = 12  // 12px par défaut pour les labels d'icônes

        // No truncation - calculate size based on full text with shortcut
        // This ensures labels can display both text and keyboard shortcut

        // Calculate actual text size
        let font = NSFont.boldSystemFont(ofSize: fontSize)
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let textSize = (label as NSString).size(withAttributes: attributes)

        // Add padding around text (12px horizontal, 2px vertical)
        // Width adapts automatically to text size
        return CGSize(
            width: textSize.width + 12,
            height: textSize.height + 2
        )
    }

    func show(highlights: [Highlight], targetScreen: NSScreen? = nil) {
        debugLog("🎨🎨🎨 HighlightRenderer.show() CALLED - highlights.count=\(highlights.count)")
        #if DEBUG
        Thread.callStackSymbols.prefix(5).forEach { debugLog("    \($0)") }
        #endif

        let renderStart = CFAbsoluteTimeGetCurrent()

        guard isEnabled else {
            debugLog("    → isEnabled=false, returning")
            return
        }

        // Set accessibility value to indicate highlights are shown
        highlightWindow?.setAccessibilityValue("true")

        debugLog("    → Setting self.highlights array, marking all as dirty")
        self.highlights = highlights

        // Mark all highlights as dirty for initial render
        markDirty(indices: Array(highlights.indices))

        // Clean up old highlight layers
        let timestamp = String(format: "%.3f", CFAbsoluteTimeGetCurrent().truncatingRemainder(dividingBy: 100))
        for hlLayers in highlightLayers {
            hlLayers.textLayer?.removeFromSuperlayer()
            hlLayers.arrowLayer?.removeFromSuperlayer()
        }
        highlightLayers.removeAll()
        currentSelectedIndex = 0  // Reset selection tracking

        // DEBUG: Log first selected element
        if !highlights.isEmpty {
            let firstElement = highlights[0]
            debugLog("   📍 Initial selected element at index 0:")
            debugLog("      - Frame: \(firstElement.frame)")
            debugLog("      - Label: \(firstElement.label ?? "nil")")
            debugLog("      - Alpha: \(firstElement.alpha)")
            debugLog("      - LineWidth: \(firstElement.lineWidth)")
            debugLog("      - IsStaticText: \(firstElement.isStaticText)")
        }

        // Create label layers for highlights with labels
        guard let metalView = metalView else { return }

        // Use the target screen (the one containing the focused window), or fall back to main screen
        let screen = targetScreen ?? NSScreen.main
        let screenHeight = screen?.frame.height ?? 0
        let screenWidth = screen?.frame.width ?? 0


        // Filter highlights with labels and track their global indices
        let highlightsWithLabels: [HighlightWithIndex] = highlights.enumerated().compactMap { index, highlight in
            guard highlight.label != nil else { return nil }
            return HighlightWithIndex(highlight: highlight, globalIndex: index)
        }

        guard !highlightsWithLabels.isEmpty else {
            // Restore window level before showing
            highlightWindow?.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) - 1)
            metalView.setNeedsDisplay(metalView.bounds)
            highlightWindow?.orderFront(nil)
            return
        }

        // PHASE 1: Show icon borders via Metal rendering (not CALayers!)
        // We DON'T create CAShapeLayers here - Metal will render everything
        for _ in highlights {
            // Just create empty HighlightLayers entries (for text labels later)
            highlightLayers.append(HighlightLayers(
                textLayer: nil,
                arrowLayer: nil
            ))
        }

        // Restore window level before showing
        highlightWindow?.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) - 1)
        metalView.setNeedsDisplay(metalView.bounds)
        highlightWindow?.orderFront(nil)

        let phase1Time = (CFAbsoluteTimeGetCurrent() - renderStart) * 1000

        // PHASE 2: Compute and show labels ASYNC (heavy computation off main thread)
        renderGeneration += 1
        let currentGeneration = renderGeneration
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self = self else { return }

            await self.computeAndShowLabelsAsync(
                highlightsWithLabels: highlightsWithLabels,
                screenWidth: screenWidth,
                screenHeight: screenHeight,
                metalView: metalView,
                generation: currentGeneration
            )
        }
    }

    private func computeAndShowLabelsAsync(
        highlightsWithLabels: [HighlightWithIndex],
        screenWidth: CGFloat,
        screenHeight: CGFloat,
        metalView: MTKView,
        generation: UInt64
    ) async {
        let computeStart = CFAbsoluteTimeGetCurrent()


        // Use Rust label placer for collision-free placement (OFF MAIN THREAD)
        let placer = RustLabelPlacer(screenWidth: screenWidth, screenHeight: screenHeight)

        // Calculate label sizes and add to placer
        struct ValidLabel {
            let globalIndex: Int  // Index in highlights array
            let labelSize: CGSize
        }
        var validLabels: [ValidLabel] = []

        for item in highlightsWithLabels {
            let highlight = item.highlight
            guard let labelText = highlight.label else { continue }
            let labelSize = calculateLabelSize(for: labelText)

            // Convert screen coords to label placer coords (both use bottom-left origin)
            let anchor = CGPoint(x: highlight.frame.midX, y: highlight.frame.midY)
            let iconSize = CGSize(width: highlight.frame.width, height: highlight.frame.height)

            // Validate geometry before passing to Rust
            guard isValidPosition(anchor),
                  isValidSize(iconSize.width),
                  isValidSize(iconSize.height),
                  isValidSize(labelSize.width),
                  isValidSize(labelSize.height) else {
                continue
            }

            // Label is valid, add to placer and track it
            validLabels.append(ValidLabel(globalIndex: item.globalIndex, labelSize: labelSize))

            placer.addLabel(
                anchor: anchor,
                iconSize: iconSize,
                labelSize: labelSize,
                text: labelText
            )
        }

        // Compute optimal positions (THIS IS THE HEAVY RUST COMPUTATION)
        let positions = placer.computePositions()

        let computeTime = (CFAbsoluteTimeGetCurrent() - computeStart) * 1000

        // RETURN TO MAIN THREAD to add label layers (CALayer requires main thread)
        await MainActor.run { [weak self] in
            guard let self = self else { return }

            // Bail out if a newer show() has been called — prevents stale labels
            guard self.renderGeneration == generation else { return }

            let layerStart = CFAbsoluteTimeGetCurrent()

            // Create label layers at computed positions and add to highlightLayers
            for (placerIndex, validLabel) in validLabels.enumerated() {
                guard placerIndex < positions.count else { continue }

                let position = positions[placerIndex]
                let labelSize = validLabel.labelSize
                let globalIndex = validLabel.globalIndex
                guard globalIndex < self.highlights.count else { continue }
                let highlight = self.highlights[globalIndex]

                guard let labelLayer = self.createLabelLayer(
                    for: highlight,
                    at: position.point,
                    size: labelSize,
                    screenHeight: screenHeight
                ) else {
                    // Skip this label if it couldn't be created (e.g., static text with no label)
                    continue
                }

                // Add arrow pointing to icon (only if not at default position)
                var arrowLayer: CAShapeLayer? = nil
                if !position.isDefaultPosition {
                    arrowLayer = self.createArrowLayer(from: labelLayer.frame, to: highlight, screenHeight: screenHeight)
                    metalView.layer?.addSublayer(arrowLayer!)
                }

                metalView.layer?.addSublayer(labelLayer)

                // Update HighlightLayers with text and arrow
                self.highlightLayers[globalIndex].textLayer = labelLayer
                self.highlightLayers[globalIndex].arrowLayer = arrowLayer
            }

            metalView.setNeedsDisplay(metalView.bounds)

            let layerTime = (CFAbsoluteTimeGetCurrent() - layerStart) * 1000
            let totalTime = (CFAbsoluteTimeGetCurrent() - computeStart) * 1000

        }
    }

    // OPTIMIZATION: Updates only the affected highlights
    // PERFORMANCE ISSUE: Currently triggers full Metal redraw for just 2 highlight changes
    // TODO: Implement differential rendering to only redraw affected rectangles
    // - Track dirty regions instead of full bounds
    // - Use separate Metal command buffers per highlight
    // - Or switch to CAShapeLayer for borders (simpler, still performant)
    func updateSelectionStyle(oldIndex: Int, newIndex: Int) {
        debugLog("🎨 HighlightRenderer.updateSelectionStyle: old=\(oldIndex), new=\(newIndex), highlights.count=\(highlights.count)")
        guard isEnabled else {
            debugLog("   ❌ isEnabled=false, returning")
            return
        }

        currentSelectedIndex = newIndex

        // DEBUG: Log selected element details (NOTE: we don't have title here, need to get from controller)
        if newIndex >= 0 && newIndex < highlights.count {
            let selected = highlights[newIndex]
            debugLog("   📍 Selected element at index \(newIndex):")
            debugLog("      - Frame: \(selected.frame)")
            debugLog("      - Label: \(selected.label ?? "nil")")
            debugLog("      - Alpha: \(selected.alpha)")
            debugLog("      - LineWidth: \(selected.lineWidth)")
            debugLog("      - IsStaticText: \(selected.isStaticText)")
            debugLog("      ⚠️  MISSING TITLE - need to log from SearchInputWindowController")
        }

        // Update highlight colors for affected indices (immutable replacement)
        for index in [oldIndex, newIndex] {
            guard index < highlights.count else { continue }

            let isSelected = index == newIndex
            let isStaticText = highlights[index].isStaticText
            let style = HighlightRenderer.styleForSelection(isSelected: isSelected, isStaticText: isStaticText)
            let newAlpha: CGFloat = isSelected ? 1.0 : (isStaticText ? 0.0 : 1.0)

            let updatedHighlight = highlights[index].withSelectionStyle(
                red: style.red,
                green: style.green,
                blue: style.blue,
                lineWidth: style.lineWidth,
                fillAlpha: style.fillAlpha,
                alpha: newAlpha
            )
            highlights[index] = updatedHighlight

            debugLog("   🎨 Updated index \(index): isSelected=\(isSelected), isStaticText=\(isStaticText), alpha=\(updatedHighlight.alpha), lineWidth=\(updatedHighlight.lineWidth), rgb=(\(updatedHighlight.red), \(updatedHighlight.green), \(updatedHighlight.blue))")

            // Update text label background color (CALayer updates are immediate)
            if index < highlightLayers.count, let textLayer = highlightLayers[index].textLayer {
                textLayer.backgroundColor = CGColor(
                    red: style.red,
                    green: style.green,
                    blue: style.blue,
                    alpha: 0.8
                )
            }
        }

        // DIFFERENTIAL RENDERING: Only mark affected highlights as dirty
        markDirty(indices: [oldIndex, newIndex])

        // Trigger redraw (draw() will only redraw dirty highlights)
        metalView?.setNeedsDisplay(metalView?.bounds ?? .zero)
    }

    func hide() {

        guard isEnabled else {
            return
        }

        // Set accessibility value to indicate highlights are hidden
        highlightWindow?.setAccessibilityValue("false")

        // Clean up all highlight layers
        for hlLayers in highlightLayers {
            hlLayers.textLayer?.removeFromSuperlayer()
            hlLayers.arrowLayer?.removeFromSuperlayer()
        }
        highlightLayers.removeAll()
        highlights = []

        // Just hide the window - keep it alive to avoid autorelease crashes
        highlightWindow?.orderOut(nil)

    }


    private func createArrowLayer(from labelRect: CGRect, to highlight: Highlight, screenHeight: CGFloat) -> CAShapeLayer {
        // Convert icon position to layer coords
        let iconCenterInLayerCoords = CGPoint(
            x: highlight.frame.midX,
            y: screenHeight - highlight.frame.midY
        )

        // Calculate which edge of the label is closest to the icon
        let labelCenter = CGPoint(x: labelRect.midX, y: labelRect.midY)
        let dx = iconCenterInLayerCoords.x - labelCenter.x
        let dy = iconCenterInLayerCoords.y - labelCenter.y

        // Determine edge point based on direction to icon
        var edgePoint = labelCenter
        let absX = abs(dx)
        let absY = abs(dy)

        if absX > absY {
            // Icon is more to the left or right
            if dx > 0 {
                // Icon is to the right
                edgePoint = CGPoint(x: labelRect.maxX, y: labelCenter.y)
            } else {
                // Icon is to the left
                edgePoint = CGPoint(x: labelRect.minX, y: labelCenter.y)
            }
        } else {
            // Icon is more above or below
            if dy > 0 {
                // Icon is below
                edgePoint = CGPoint(x: labelCenter.x, y: labelRect.maxY)
            } else {
                // Icon is above
                edgePoint = CGPoint(x: labelCenter.x, y: labelRect.minY)
            }
        }

        // Create curved path from edge to icon
        let path = CGMutablePath()
        path.move(to: edgePoint)

        // Calculate control point for quadratic curve
        // Offset perpendicular to the line for a nice curve
        let midX = (edgePoint.x + iconCenterInLayerCoords.x) / 2
        let midY = (edgePoint.y + iconCenterInLayerCoords.y) / 2

        // Perpendicular offset (20px to the side)
        let perpDx = -(iconCenterInLayerCoords.y - edgePoint.y)
        let perpDy = iconCenterInLayerCoords.x - edgePoint.x
        let perpLength = sqrt(perpDx * perpDx + perpDy * perpDy)

        let curveOffset: CGFloat = 20
        let controlPoint = CGPoint(
            x: midX + (perpDx / perpLength) * curveOffset,
            y: midY + (perpDy / perpLength) * curveOffset
        )

        // Add quadratic curve instead of straight line
        path.addQuadCurve(to: iconCenterInLayerCoords, control: controlPoint)

        // Calculate arrowhead triangle at icon end (tangent to curve)
        // For quadratic curve, tangent at end is from control point to end point
        let arrowDx = iconCenterInLayerCoords.x - controlPoint.x
        let arrowDy = iconCenterInLayerCoords.y - controlPoint.y
        let angle = atan2(arrowDy, arrowDx)
        let arrowLength: CGFloat = 8
        let arrowAngle: CGFloat = .pi / 6  // 30 degrees

        let arrowPoint1 = CGPoint(
            x: iconCenterInLayerCoords.x - arrowLength * cos(angle - arrowAngle),
            y: iconCenterInLayerCoords.y - arrowLength * sin(angle - arrowAngle)
        )
        let arrowPoint2 = CGPoint(
            x: iconCenterInLayerCoords.x - arrowLength * cos(angle + arrowAngle),
            y: iconCenterInLayerCoords.y - arrowLength * sin(angle + arrowAngle)
        )

        // Add arrowhead triangle
        path.move(to: arrowPoint1)
        path.addLine(to: iconCenterInLayerCoords)
        path.addLine(to: arrowPoint2)

        // Create shape layer
        let arrowLayer = CAShapeLayer()
        arrowLayer.path = path
        arrowLayer.strokeColor = NSColor(
            red: highlight.red,
            green: highlight.green,
            blue: highlight.blue,
            alpha: 1.0
        ).cgColor
        arrowLayer.lineWidth = 2.0
        arrowLayer.lineCap = .round
        arrowLayer.lineJoin = .round
        arrowLayer.fillColor = nil

        return arrowLayer
    }

    private func createLabelLayer(
        for highlight: Highlight,
        at position: CGPoint,
        size: CGSize,
        screenHeight: CGFloat
    ) -> CATextLayer? {
        guard let labelText = highlight.label else {
            // This can happen for static text elements which have no labels
            debugLog("   ⚠️ createLabelLayer called for highlight without label (likely static text)")
            return nil
        }

        // No truncation - display full text with shortcut
        let label = labelText

        // Convert position from screen coords (bottom-left) to layer coords (top-left)
        let layerY = screenHeight - position.y - size.height

        // Use consistent font size (12px as specified)
        let fontSize: CGFloat = 12

        // Create text layer
        let textLayer = CATextLayer()
        textLayer.frame = CGRect(
            x: position.x,
            y: layerY,
            width: size.width,
            height: size.height
        )
        textLayer.string = label
        textLayer.fontSize = fontSize
        textLayer.font = NSFont.boldSystemFont(ofSize: fontSize)
        textLayer.alignmentMode = .center
        // Black text on highlight-colored background
        textLayer.foregroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        textLayer.backgroundColor = CGColor(
            red: highlight.red,
            green: highlight.green,
            blue: highlight.blue,
            alpha: 0.8
        )
        textLayer.cornerRadius = 0  // No radius
        textLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0

        return textLayer
    }

    private func drawHighlights(in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        // Always draw ALL highlights - Metal clears the buffer each frame
        // Dirty tracking is only used for CALayer updates, not Metal rendering

        // Get the selected element's frame to handle overlapping elements
        let selectedFrame = currentSelectedIndex >= 0 && currentSelectedIndex < highlights.count
            ? highlights[currentSelectedIndex].frame
            : nil

        for index in highlights.indices {
            guard index < highlights.count else { continue }
            let highlight = highlights[index]

            // Skip non-selected elements that overlap with the selected element
            // This prevents yellow borders from being drawn over green selected borders
            if index != currentSelectedIndex,
               let selectedFrame = selectedFrame,
               highlight.frame == selectedFrame {
                continue
            }

            // Draw fill if selected
            if highlight.fillAlpha > 0.0 {
                drawRect(highlight.frame, red: highlight.red, green: highlight.green, blue: highlight.blue, alpha: highlight.fillAlpha,
                        lineWidth: 0.0,
                        filled: true,
                        in: renderEncoder, screenSize: screenSize)
            }

            // Draw border
            drawRect(highlight.frame, red: highlight.red, green: highlight.green, blue: highlight.blue, alpha: highlight.alpha,
                    lineWidth: highlight.lineWidth,
                    filled: false,
                    in: renderEncoder, screenSize: screenSize)
        }

        // Clear dirty markers after drawing
        clearDirty()
    }

    // OPTIMIZATION: Get or create a buffer from the pool
    private func getVertexBuffer(size: Int) -> MTLBuffer? {
        guard let device = device else { return nil }

        // Reset index at start of frame
        if currentBufferIndex == 0 {
            // Frame started, reuse existing buffers
        }

        // Try to reuse existing buffer
        if currentBufferIndex < vertexBufferPool.count {
            let buffer = vertexBufferPool[currentBufferIndex]
            currentBufferIndex += 1

            // Check if buffer is large enough
            if buffer.length >= size {
                return buffer
            }
        }

        // Create new buffer if pool is not full
        if vertexBufferPool.count < maxBuffersInPool {
            if let newBuffer = device.makeBuffer(length: size, options: .storageModeShared) {
                vertexBufferPool.append(newBuffer)
                currentBufferIndex = vertexBufferPool.count
                return newBuffer
            }
        }

        // Fallback: create temporary buffer (not pooled)
        return device.makeBuffer(length: size, options: .storageModeShared)
    }

    private func resetBufferPool() {
        currentBufferIndex = 0
    }

    private func drawRect(_ rect: CGRect, red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat,
                         lineWidth: CGFloat, filled: Bool, in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        guard device != nil else { return }

        // Convert rect to normalized device coordinates (-1 to 1)
        let x1 = Float((rect.minX / screenSize.width) * 2 - 1)
        let y1 = Float(1 - (rect.maxY / screenSize.height) * 2)
        let x2 = Float((rect.maxX / screenSize.width) * 2 - 1)
        let y2 = Float(1 - (rect.minY / screenSize.height) * 2)

        let r = Float(red)
        let g = Float(green)
        let b = Float(blue)
        let a = Float(alpha)

        if filled {
            // Draw filled rectangle (selected item)
            let fillAlpha = a * 0.3  // Semi-transparent fill
            var vertices: [Float] = [
                // Two triangles to fill the rectangle
                // Triangle 1
                x1, y1, r, g, b, fillAlpha,
                x2, y1, r, g, b, fillAlpha,
                x1, y2, r, g, b, fillAlpha,
                // Triangle 2
                x2, y1, r, g, b, fillAlpha,
                x2, y2, r, g, b, fillAlpha,
                x1, y2, r, g, b, fillAlpha,
            ]

            let size = vertices.count * MemoryLayout<Float>.size
            if let vertexBuffer = getVertexBuffer(size: size) {
                memcpy(vertexBuffer.contents(), &vertices, size)
                renderEncoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
                renderEncoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
            }
        }

        // Always draw border on top
        var vertices: [Float] = [
            // Bottom
            x1, y2, r, g, b, a,
            x2, y2, r, g, b, a,
            // Right
            x2, y2, r, g, b, a,
            x2, y1, r, g, b, a,
            // Top
            x2, y1, r, g, b, a,
            x1, y1, r, g, b, a,
            // Left
            x1, y1, r, g, b, a,
            x1, y2, r, g, b, a,
        ]

        let size = vertices.count * MemoryLayout<Float>.size
        if let vertexBuffer = getVertexBuffer(size: size) {
            memcpy(vertexBuffer.contents(), &vertices, size)
            renderEncoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
            renderEncoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: 8)
        }
    }

    // MTKViewDelegate methods
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard isEnabled,
              let commandQueue = commandQueue,
              let pipelineState = pipelineState else {
            return
        }

        // OPTIMIZATION: Reset buffer pool at start of frame
        resetBufferPool()

        let currentTime = CFAbsoluteTimeGetCurrent()
        let deltaTime = currentTime - lastFrameTime

        #if DEBUG
        // FPS monitoring for debug builds only
        if deltaTime > 0 {
            frameCount += 1
            if frameCount % 60 == 0 {
                let fps = 1.0 / deltaTime
                if fps < 55 {
                    debugPrint("HighlightRenderer: Dropped frames, FPS: \(fps)")
                }
            }
        }
        #endif

        lastFrameTime = currentTime

        guard let drawable = view.currentDrawable,
              let renderPassDescriptor = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let renderEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
            return
        }

        renderEncoder.setRenderPipelineState(pipelineState)

        if let screenSize = NSScreen.main?.frame.size {
            drawHighlights(in: renderEncoder, screenSize: screenSize)
        }

        renderEncoder.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}

extension CGRect {
    var midPoint: CGPoint {
        CGPoint(x: midX, y: midY)
    }
}
