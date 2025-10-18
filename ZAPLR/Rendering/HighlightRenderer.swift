import Metal
import MetalKit
import AppKit

// Spatial grid for fast collision detection
private class SpatialGrid {
    private var grid: [Int: [CGRect]] = [:]
    private let cellSize: CGFloat = 100.0

    func add(_ rect: CGRect) {
        for cellKey in cellsIntersecting(rect) {
            grid[cellKey, default: []].append(rect)
        }
    }

    func hasCollision(with rect: CGRect, excluding: CGRect) -> Bool {
        for cellKey in cellsIntersecting(rect) {
            if let rects = grid[cellKey] {
                for existingRect in rects {
                    if existingRect != excluding && existingRect.intersects(rect) {
                        return true
                    }
                }
            }
        }
        return false
    }

    private func cellsIntersecting(_ rect: CGRect) -> [Int] {
        let minCellX = Int(rect.minX / cellSize)
        let maxCellX = Int(rect.maxX / cellSize)
        let minCellY = Int(rect.minY / cellSize)
        let maxCellY = Int(rect.maxY / cellSize)

        var cells: [Int] = []
        for x in minCellX...maxCellX {
            for y in minCellY...maxCellY {
                cells.append(x * 10000 + y)
            }
        }
        return cells
    }
}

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
    private var labelLayers: [CATextLayer] = []

    private var highlights: [Highlight] = []
    private var lastFrameTime: CFAbsoluteTime = 0
    private var frameCount = 0
    private var isEnabled: Bool = false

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

    func show(highlights: [Highlight]) {
        let renderStart = CFAbsoluteTimeGetCurrent()

        guard isEnabled else {
            print("⚠️ HighlightRenderer.show() called but renderer is disabled")
            logToFile("⚠️ HighlightRenderer disabled")
            return
        }

        self.highlights = highlights
        print("✨ HighlightRenderer.show() called with \(highlights.count) highlights")
        logToFile("✨ Showing \(highlights.count) highlights")

        // Clean up old label layers
        for layer in labelLayers {
            layer.removeFromSuperlayer()
        }
        labelLayers.removeAll()

        // Create label layers for highlights with labels
        guard let metalView = metalView else { return }

        var existingLabelRects: [CGRect] = []

        // Convert highlight frames to CALayer coordinates for collision detection
        let screenHeight = NSScreen.main?.frame.height ?? 0
        let highlightFramesInLayerCoords = highlights.map { highlight -> CGRect in
            // Convert from screen coords (bottom-left origin) to CALayer coords (top-left origin)
            return CGRect(
                x: highlight.frame.minX,
                y: screenHeight - highlight.frame.maxY,  // Flip Y-axis
                width: highlight.frame.width,
                height: highlight.frame.height
            )
        }

        // Build spatial grid for fast collision detection
        let spatialGrid = SpatialGrid()
        for highlightFrame in highlightFramesInLayerCoords {
            spatialGrid.add(highlightFrame)
        }

        for highlight in highlights where highlight.label != nil {
            let labelLayer = createLabelLayer(
                for: highlight,
                in: metalView,
                existingLabels: existingLabelRects,
                highlightFramesInLayerCoords: highlightFramesInLayerCoords,
                spatialGrid: spatialGrid
            )
            metalView.layer?.addSublayer(labelLayer)
            labelLayers.append(labelLayer)

            // Track this label's position for collision detection
            existingLabelRects.append(labelLayer.frame)
            spatialGrid.add(labelLayer.frame)
        }

        metalView.setNeedsDisplay(metalView.bounds)
        highlightWindow?.orderFront(nil)
        print("   Window ordered front at level \(highlightWindow?.level.rawValue ?? -1)")
        logToFile("   Window level: \(highlightWindow?.level.rawValue ?? -1), visible: \(highlightWindow?.isVisible ?? false)")

        let renderTime = (CFAbsoluteTimeGetCurrent() - renderStart) * 1000
        debugLog("⏱️ Render \(highlights.count) highlights in \(String(format: "%.1f", renderTime))ms")
    }

    func hide() {
        guard isEnabled else { return }

        highlightWindow?.orderOut(nil)

        // Clean up label layers
        for layer in labelLayers {
            layer.removeFromSuperlayer()
        }
        labelLayers.removeAll()

        highlights = []
    }

    private func findBestLabelPosition(
        for highlight: Highlight,
        labelSize: CGSize,
        screenHeight: CGFloat,
        existingLabels: [CGRect],
        highlightFramesInLayerCoords: [CGRect],
        spatialGrid: SpatialGrid
    ) -> (position: CGPoint, isOutside: Bool) {

        // Calculate what this highlight looks like in CALayer coords
        let thisHighlightInLayerCoords = CGRect(
            x: highlight.frame.minX,
            y: screenHeight - highlight.frame.maxY,
            width: highlight.frame.width,
            height: highlight.frame.height
        )

        // Check if label fits inside highlight (prefer inside when possible)
        let labelFitsInside = labelSize.width <= (highlight.frame.width - 8)

        if labelFitsInside {
            // Position inside, right-aligned
            let insidePosition = CGPoint(
                x: highlight.frame.maxX - labelSize.width - 4,
                y: screenHeight - highlight.frame.midY - labelSize.height / 2
            )
            let insideRect = CGRect(origin: insidePosition, size: labelSize)

            // Use spatial grid for fast collision detection
            let hasCollision = spatialGrid.hasCollision(with: insideRect, excluding: thisHighlightInLayerCoords)

            if !hasCollision {
                return (insidePosition, false)
            }
        }

        // Try positions around the element (limited to 3 for performance)
        // PRIORITY: top > right > center (skipping bottom and left)
        let positions: [(CGPoint, String)] = [
            // Top (preferred for outside - works best for horizontal layouts)
            (CGPoint(
                x: highlight.frame.midX - labelSize.width / 2,
                y: screenHeight - highlight.frame.minY - labelSize.height - 4
            ), "top"),

            // Right (horizontal fallback)
            (CGPoint(
                x: highlight.frame.maxX + 4,
                y: screenHeight - highlight.frame.midY - labelSize.height / 2
            ), "right"),
        ]

        // Find first position without collision using spatial grid
        for (position, _) in positions {
            let testRect = CGRect(origin: position, size: labelSize)
            let hasCollision = spatialGrid.hasCollision(with: testRect, excluding: thisHighlightInLayerCoords)

            if !hasCollision {
                return (position, true)
            }
        }

        // Fallback: place at center of highlight (even if collision)
        let centerPosition = CGPoint(
            x: highlight.frame.midX - labelSize.width / 2,
            y: screenHeight - highlight.frame.midY - labelSize.height / 2
        )
        return (centerPosition, false)
    }

    private func createLabelLayer(
        for highlight: Highlight,
        in metalView: MTKView,
        existingLabels: [CGRect],
        highlightFramesInLayerCoords: [CGRect],
        spatialGrid: SpatialGrid
    ) -> CATextLayer {
        guard let label = highlight.label else {
            fatalError("createLabelLayer called without label")
        }

        let screenHeight = NSScreen.main?.frame.height ?? 0
        let fontSize: CGFloat = 14
        let font = NSFont.boldSystemFont(ofSize: fontSize)

        // Calculate actual text size
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let textSize = (label as NSString).size(withAttributes: attributes)

        // Add small padding around text (6px horizontal, 2px vertical)
        let labelSize = CGSize(
            width: textSize.width + 12,
            height: textSize.height + 4
        )

        // Find best position avoiding collisions with BOTH labels and highlights
        let (labelOrigin, isOutside) = findBestLabelPosition(
            for: highlight,
            labelSize: labelSize,
            screenHeight: screenHeight,
            existingLabels: existingLabels,
            highlightFramesInLayerCoords: highlightFramesInLayerCoords,
            spatialGrid: spatialGrid
        )

        // Create text layer
        let textLayer = CATextLayer()
        textLayer.frame = CGRect(origin: labelOrigin, size: labelSize)
        textLayer.string = label
        textLayer.fontSize = fontSize
        textLayer.font = font
        textLayer.alignmentMode = .center
        // Use highlight colors (black text on highlight-colored background)
        textLayer.foregroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        textLayer.backgroundColor = CGColor(
            red: highlight.red,
            green: highlight.green,
            blue: highlight.blue,
            alpha: 0.95
        )
        textLayer.cornerRadius = 4
        textLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0

        return textLayer
    }

    private func drawHighlights(in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        for highlight in highlights {
            // Draw fill if fillAlpha > 0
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
