import Metal
import MetalKit
import AppKit

// Global logging function for HighlightRenderer
fileprivate func logToFile(_ message: String) {
    let logPath = "/tmp/zaplr-debug.log"
    let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
    let logMessage = "[\(timestamp)] \(message)\n"
    if let data = logMessage.data(using: .utf8) {
        if FileManager.default.fileExists(atPath: logPath) {
            if let fileHandle = FileHandle(forWritingAtPath: logPath) {
                fileHandle.seekToEndOfFile()
                fileHandle.write(data)
                fileHandle.closeFile()
            }
        } else {
            try? data.write(to: URL(fileURLWithPath: logPath))
        }
    }
}

class HighlightRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let pipelineState: MTLRenderPipelineState?

    private var highlightWindow: NSWindow?
    private var metalView: MTKView?

    // Structure to group all layers for a single highlight
    struct HighlightLayers {
        let iconBorder: CAShapeLayer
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
    private var currentSelectedIndex: Int = 0

    // Centralized style logic - single source of truth
    static func styleForSelection(isSelected: Bool) -> (red: CGFloat, green: CGFloat, blue: CGFloat, lineWidth: CGFloat, fillAlpha: CGFloat) {
        if isSelected {
            return (0.0, 0.788, 0.318, 3.0, 0.5)  // Green
        } else {
            return (0.941, 0.694, 0.0, 2.0, 0.0)  // Yellow
        }
    }

    // OPTIMIZATION: Buffer pool to avoid allocating new buffers every frame (2-3ms improvement)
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
    }

    override init() {
        print("🔧 HighlightRenderer.init() starting...")
        logToFile("🔧 HighlightRenderer.init() starting...")

        // Initialize Metal within an autorelease pool to ensure proper cleanup
        var tempDevice: MTLDevice? = nil
        var tempCommandQueue: MTLCommandQueue? = nil
        var tempPipelineState: MTLRenderPipelineState? = nil
        var tempIsEnabled = false

        autoreleasepool {
            // Step 1: Check if Metal device is available
            guard let device = MTLCreateSystemDefaultDevice() else {
                print("❌ Metal device not available")
                logToFile("❌ Metal device not available")
                return
            }
            print("✅ Metal device created: \(device.name)")
            logToFile("✅ Metal device: \(device.name)")
            tempDevice = device

            // Step 2: Create command queue
            guard let commandQueue = device.makeCommandQueue() else {
                print("❌ Failed to create Metal command queue")
                logToFile("❌ Failed to create command queue")
                return
            }
            print("✅ Command queue created")
            logToFile("✅ Command queue created")
            tempCommandQueue = commandQueue

            // Step 3: Load shader library
            guard let library = device.makeDefaultLibrary() else {
                print("❌ Failed to load default Metal library (shaders not compiled)")
                logToFile("❌ Default library not found - shaders missing")
                return
            }
            print("✅ Default library loaded")
            logToFile("✅ Default library loaded")

            // Step 4: Load vertex function
            guard let vertexFunction = library.makeFunction(name: "vertex_main") else {
                print("❌ Failed to load vertex_main function")
                logToFile("❌ vertex_main function not found")
                return
            }
            print("✅ vertex_main loaded")
            logToFile("✅ vertex_main loaded")

            // Step 5: Load fragment function
            guard let fragmentFunction = library.makeFunction(name: "fragment_main") else {
                print("❌ Failed to load fragment_main function")
                logToFile("❌ fragment_main function not found")
                return
            }
            print("✅ fragment_main loaded")
            logToFile("✅ fragment_main loaded")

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
                print("✅ Metal renderer initialized successfully")
                logToFile("✅ Metal renderer fully initialized")
            } catch {
                print("⚠️ Failed to create Metal pipeline state: \(error)")
                logToFile("⚠️ Pipeline creation failed: \(error.localizedDescription)")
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
            print("⚠️ Metal renderer disabled, highlights will not work")
            logToFile("⚠️ Renderer disabled - no highlights available")
        }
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
        window.setAccessibilityValue("false")  // Initially hidden

        let metalView = MTKView(frame: screen.frame, device: device)
        metalView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        metalView.layer?.isOpaque = false
        metalView.framebufferOnly = false
        metalView.delegate = self

        window.contentView = metalView

        self.highlightWindow = window
        self.metalView = metalView

        print("✅ HighlightRenderer window created at level \(window.level.rawValue)")
        debugLog("🪟 Highlight window level: \(window.level.rawValue)")
    }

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
        let renderStart = CFAbsoluteTimeGetCurrent()

        guard isEnabled else {
            print("⚠️ HighlightRenderer.show() called but renderer is disabled")
            logToFile("⚠️ HighlightRenderer disabled")
            return
        }

        // Set accessibility value to indicate highlights are shown
        highlightWindow?.setAccessibilityValue("true")

        self.highlights = highlights
        print("✨ HighlightRenderer.show() called with \(highlights.count) highlights")
        logToFile("✨ Showing \(highlights.count) highlights")

        // Clean up old highlight layers
        let timestamp = String(format: "%.3f", CFAbsoluteTimeGetCurrent().truncatingRemainder(dividingBy: 100))
        debugLog("[\(timestamp)] 🗑️ HighlightRenderer.show() - REMOVING \(highlightLayers.count) old layers")
        for hlLayers in highlightLayers {
            hlLayers.iconBorder.removeFromSuperlayer()
            hlLayers.textLayer?.removeFromSuperlayer()
            hlLayers.arrowLayer?.removeFromSuperlayer()
        }
        highlightLayers.removeAll()
        currentSelectedIndex = 0  // Reset selection tracking
        debugLog("[\(timestamp)] 🆕 HighlightRenderer.show() - Will create \(highlights.count) NEW layers")

        // Create label layers for highlights with labels
        guard let metalView = metalView else { return }

        // Use the target screen (the one containing the focused window), or fall back to main screen
        let screen = targetScreen ?? NSScreen.main
        let screenHeight = screen?.frame.height ?? 0
        let screenWidth = screen?.frame.width ?? 0

        debugLog("🖥️ Using screen: \(screen?.localizedName ?? "unknown") - \(screenWidth)x\(screenHeight)")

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
        debugLog("⚡ PHASE 1: Preparing \(highlights.count) highlights for Metal rendering")
        for highlight in highlights {
            // Just create empty HighlightLayers entries (for text labels later)
            highlightLayers.append(HighlightLayers(
                iconBorder: CAShapeLayer(), // Dummy layer, not used for rendering
                textLayer: nil,
                arrowLayer: nil
            ))
        }

        // Restore window level before showing
        highlightWindow?.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) - 1)
        metalView.setNeedsDisplay(metalView.bounds)
        highlightWindow?.orderFront(nil)

        let phase1Time = (CFAbsoluteTimeGetCurrent() - renderStart) * 1000
        debugLog("✅ PHASE 1 complete: borders shown in \(String(format: "%.1f", phase1Time))ms")

        // PHASE 2: Compute and show labels ASYNC (heavy computation off main thread)
        debugLog("🔄 PHASE 2: Computing label positions async...")
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self = self else { return }

            await self.computeAndShowLabelsAsync(
                highlightsWithLabels: highlightsWithLabels,
                screenWidth: screenWidth,
                screenHeight: screenHeight,
                metalView: metalView
            )
        }
    }

    private func computeAndShowLabelsAsync(
        highlightsWithLabels: [HighlightWithIndex],
        screenWidth: CGFloat,
        screenHeight: CGFloat,
        metalView: MTKView
    ) async {
        let computeStart = CFAbsoluteTimeGetCurrent()

        debugLog("📊 Using Rust label placement for \(highlightsWithLabels.count) labels")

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

            // Validate values before passing to Rust
            if anchor.x.isNaN || anchor.x.isInfinite {
                debugLog("❌ ERROR: Label #\(item.globalIndex) '\(labelText)' has invalid anchor.x: \(anchor.x)")
                debugLog("   highlight.frame: \(highlight.frame)")
                continue
            }
            if anchor.y.isNaN || anchor.y.isInfinite {
                debugLog("❌ ERROR: Label #\(item.globalIndex) '\(labelText)' has invalid anchor.y: \(anchor.y)")
                debugLog("   highlight.frame: \(highlight.frame)")
                continue
            }
            if iconSize.width.isNaN || iconSize.width.isInfinite || iconSize.width <= 0 {
                debugLog("❌ ERROR: Label #\(item.globalIndex) '\(labelText)' has invalid iconSize.width: \(iconSize.width)")
                debugLog("   highlight.frame: \(highlight.frame)")
                continue
            }
            if iconSize.height.isNaN || iconSize.height.isInfinite || iconSize.height <= 0 {
                debugLog("❌ ERROR: Label #\(item.globalIndex) '\(labelText)' has invalid iconSize.height: \(iconSize.height)")
                debugLog("   highlight.frame: \(highlight.frame)")
                continue
            }
            if labelSize.width.isNaN || labelSize.width.isInfinite || labelSize.width <= 0 {
                debugLog("❌ ERROR: Label #\(item.globalIndex) '\(labelText)' has invalid labelSize.width: \(labelSize.width)")
                continue
            }
            if labelSize.height.isNaN || labelSize.height.isInfinite || labelSize.height <= 0 {
                debugLog("❌ ERROR: Label #\(item.globalIndex) '\(labelText)' has invalid labelSize.height: \(labelSize.height)")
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
        debugLog("   Computed \(positions.count) label positions in \(String(format: "%.1f", computeTime))ms")

        // RETURN TO MAIN THREAD to add label layers (CALayer requires main thread)
        await MainActor.run { [weak self] in
            guard let self = self else { return }

            let layerStart = CFAbsoluteTimeGetCurrent()

            // Create label layers at computed positions and add to highlightLayers
            for (placerIndex, validLabel) in validLabels.enumerated() {
                guard placerIndex < positions.count else { continue }

                let position = positions[placerIndex]
                let labelSize = validLabel.labelSize
                let globalIndex = validLabel.globalIndex
                guard globalIndex < self.highlights.count else { continue }
                let highlight = self.highlights[globalIndex]

                let labelLayer = self.createLabelLayer(
                    for: highlight,
                    at: position.point,
                    size: labelSize,
                    screenHeight: screenHeight
                )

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
            print("   Labels added, window already visible")

            let layerTime = (CFAbsoluteTimeGetCurrent() - layerStart) * 1000
            let totalTime = (CFAbsoluteTimeGetCurrent() - computeStart) * 1000

            debugLog("✅ PHASE 2 complete:")
            debugLog("   Rust computation: \(String(format: "%.1f", computeTime))ms")
            debugLog("   Layer creation: \(String(format: "%.1f", layerTime))ms")
            debugLog("   Total async time: \(String(format: "%.1f", totalTime))ms")
        }
    }

    func updateSelectionStyle(selectedIndex: Int) {
        // Optimized: Update only visual styles without recalculating positions
        let timestamp = String(format: "%.3f", CFAbsoluteTimeGetCurrent().truncatingRemainder(dividingBy: 100))

        guard isEnabled, selectedIndex < highlights.count else {
            debugLog("[\(timestamp)] ⚠️ updateSelectionStyle: guard failed - isEnabled: \(isEnabled), selectedIndex: \(selectedIndex), highlights.count: \(highlights.count)")
            return
        }

        // Update the stored selected index
        let oldIndex = currentSelectedIndex
        currentSelectedIndex = selectedIndex

        debugLog("[\(timestamp)] 🎨 updateSelectionStyle CALLED: oldIndex=\(oldIndex), newIndex=\(selectedIndex), highlightLayers.count=\(highlightLayers.count)")

        // Update text label colors for the affected indices
        for index in [oldIndex, selectedIndex] {
            guard index < highlightLayers.count else {
                debugLog("   ⚠️ Skipping index \(index) - out of bounds")
                continue
            }

            let isSelected = index == selectedIndex
            let style = HighlightRenderer.styleForSelection(isSelected: isSelected)

            debugLog("   → Updating index \(index): isSelected=\(isSelected), fillAlpha=\(style.fillAlpha)")

            // Update text label background color (if exists)
            let layers = highlightLayers[index]
            if let textLayer = layers.textLayer {
                textLayer.backgroundColor = CGColor(
                    red: style.red,
                    green: style.green,
                    blue: style.blue,
                    alpha: 0.8
                )
            }
        }

        // Trigger Metal redraw - drawHighlights() will use currentSelectedIndex to determine colors
        metalView?.setNeedsDisplay(metalView?.bounds ?? .zero)

        let endTimestamp = String(format: "%.3f", CFAbsoluteTimeGetCurrent().truncatingRemainder(dividingBy: 100))
        debugLog("[\(endTimestamp)] ✅ updateSelectionStyle DONE")
    }

    func hide() {
        debugLog("🎨 HighlightRenderer.hide() called - isEnabled: \(isEnabled), highlightLayers count: \(highlightLayers.count)")
        debugLog("   highlightWindow exists: \(highlightWindow != nil)")
        debugLog("   highlightWindow.isVisible: \(highlightWindow?.isVisible ?? false)")

        guard isEnabled else {
            debugLog("   ⚠️ Renderer not enabled - returning")
            return
        }

        // Set accessibility value to indicate highlights are hidden
        highlightWindow?.setAccessibilityValue("false")

        debugLog("   → Removing \(highlightLayers.count) layers")
        // Clean up all highlight layers
        for hlLayers in highlightLayers {
            hlLayers.iconBorder.removeFromSuperlayer()
            hlLayers.textLayer?.removeFromSuperlayer()
            hlLayers.arrowLayer?.removeFromSuperlayer()
        }
        highlightLayers.removeAll()
        highlights = []

        debugLog("   → Hiding highlight window with orderOut()")
        // Just hide the window - keep it alive to avoid autorelease crashes
        highlightWindow?.orderOut(nil)
        debugLog("   → Window hidden")

        debugLog("   ✅ HighlightRenderer.hide() completed")
    }

    private func createIconBorderLayer(for highlight: Highlight, screenHeight: CGFloat) -> CAShapeLayer {
        // Convert icon position to layer coords (flip Y axis)
        let iconFrame = CGRect(
            x: highlight.frame.minX,
            y: screenHeight - highlight.frame.maxY,
            width: highlight.frame.width,
            height: highlight.frame.height
        )

        // Create path for rectangle border (no radius)
        let path = CGPath(
            rect: iconFrame,
            transform: nil
        )

        // Create shape layer with border color from highlight (green if selected, yellow otherwise)
        let borderLayer = CAShapeLayer()
        borderLayer.path = path
        borderLayer.strokeColor = NSColor(red: highlight.red, green: highlight.green, blue: highlight.blue, alpha: 0.8).cgColor
        borderLayer.lineWidth = highlight.lineWidth

        // Set initial fillColor based on highlight's fillAlpha
        if highlight.fillAlpha > 0 {
            borderLayer.fillColor = NSColor(red: highlight.red, green: highlight.green, blue: highlight.blue, alpha: highlight.fillAlpha).cgColor
        } else {
            borderLayer.fillColor = NSColor.clear.cgColor
        }

        return borderLayer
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
    ) -> CATextLayer {
        guard let labelText = highlight.label else {
            fatalError("createLabelLayer called without label")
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
        // Log every 30 frames (0.5 seconds at 60fps)
        if frameCount % 30 == 0 {
            debugLog("🎨 Metal drawHighlights() - currentSelectedIndex: \(currentSelectedIndex), highlights.count: \(highlights.count)")
        }

        for (index, highlight) in highlights.enumerated() {
            // Determine if this element is selected by checking against currentSelectedIndex
            let isSelected = index == currentSelectedIndex
            let style = HighlightRenderer.styleForSelection(isSelected: isSelected)

            // Log fill decisions every 30 frames
            if frameCount % 30 == 0 && index < 3 {
                debugLog("   index \(index): isSelected=\(isSelected), fillAlpha=\(style.fillAlpha), WILL_DRAW_FILL=\(style.fillAlpha > 0.0)")
            }

            // Draw fill if selected (use style.fillAlpha, not highlight.fillAlpha!)
            if style.fillAlpha > 0.0 {
                drawRect(highlight.frame, red: style.red, green: style.green, blue: style.blue, alpha: style.fillAlpha,
                        lineWidth: 0.0,
                        filled: true,
                        in: renderEncoder, screenSize: screenSize)
            }

            // Draw border (use style colors and lineWidth)
            drawRect(highlight.frame, red: style.red, green: style.green, blue: style.blue, alpha: highlight.alpha,
                    lineWidth: style.lineWidth,
                    filled: false,
                    in: renderEncoder, screenSize: screenSize)
        }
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

    private func drawLine(from start: CGPoint, to end: CGPoint, color: NSColor, lineWidth: CGFloat,
                         in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        guard let device = device else { return }

        // Convert to normalized device coordinates
        let x1 = Float((start.x / screenSize.width) * 2 - 1)
        let y1 = Float(1 - (start.y / screenSize.height) * 2)
        let x2 = Float((end.x / screenSize.width) * 2 - 1)
        let y2 = Float(1 - (end.y / screenSize.height) * 2)

        guard let colorComponents = color.cgColor.components, colorComponents.count >= 3 else {
            return
        }

        let r = Float(colorComponents[0])
        let g = Float(colorComponents[1])
        let b = Float(colorComponents[2])
        let a = Float(colorComponents.count > 3 ? colorComponents[3] * 0.5 : 0.5)

        var vertices: [Float] = [
            x1, y1, r, g, b, a,
            x2, y2, r, g, b, a,
        ]

        let vertexBuffer = device.makeBuffer(bytes: &vertices,
                                            length: vertices.count * MemoryLayout<Float>.size,
                                            options: [])

        renderEncoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        renderEncoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: 2)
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

        if deltaTime > 0 {
            frameCount += 1
            if frameCount % 60 == 0 {
                let fps = 1.0 / deltaTime
                if fps < 55 {
                    print("⚠️ Rendering FPS: \(fps) (target: 60)")
                }
            }
        }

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
