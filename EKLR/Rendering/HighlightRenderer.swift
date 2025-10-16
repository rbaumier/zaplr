import Metal
import MetalKit
import AppKit

// Global logging function for HighlightRenderer
fileprivate func logToFile(_ message: String) {
    let logPath = "/tmp/eklr-debug.log"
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
    private var labelWindows: [NSWindow] = []

    private var highlights: [Highlight] = []
    private var lastFrameTime: CFAbsoluteTime = 0
    private var frameCount = 0
    private var isEnabled: Bool = false

    struct Highlight {
        let frame: CGRect
        let color: NSColor
        let lineWidth: CGFloat
        let connectionStart: CGPoint
        let connectionEnd: CGPoint
        let label: String?  // Keyboard shortcut label (e.g., "⌘1")
    }

    override init() {
        print("🔧 HighlightRenderer.init() starting...")
        logToFile("🔧 HighlightRenderer.init() starting...")

        // Try to initialize Metal - but don't crash if it fails
        var tempDevice: MTLDevice? = nil
        var tempCommandQueue: MTLCommandQueue? = nil
        var tempPipelineState: MTLRenderPipelineState? = nil

        // Step 1: Check if Metal device is available
        guard let device = MTLCreateSystemDefaultDevice() else {
            print("❌ Metal device not available")
            logToFile("❌ Metal device not available")
            self.device = nil
            self.commandQueue = nil
            self.pipelineState = nil
            super.init()
            return
        }
        print("✅ Metal device created: \(device.name)")
        logToFile("✅ Metal device: \(device.name)")
        tempDevice = device

        // Step 2: Create command queue
        guard let commandQueue = device.makeCommandQueue() else {
            print("❌ Failed to create Metal command queue")
            logToFile("❌ Failed to create command queue")
            self.device = nil
            self.commandQueue = nil
            self.pipelineState = nil
            super.init()
            return
        }
        print("✅ Command queue created")
        logToFile("✅ Command queue created")
        tempCommandQueue = commandQueue

        // Step 3: Load shader library
        guard let library = device.makeDefaultLibrary() else {
            print("❌ Failed to load default Metal library (shaders not compiled)")
            logToFile("❌ Default library not found - shaders missing")
            self.device = tempDevice
            self.commandQueue = tempCommandQueue
            self.pipelineState = nil
            super.init()
            return
        }
        print("✅ Default library loaded")
        logToFile("✅ Default library loaded")

        // Step 4: Load vertex function
        guard let vertexFunction = library.makeFunction(name: "vertex_main") else {
            print("❌ Failed to load vertex_main function")
            logToFile("❌ vertex_main function not found")
            self.device = tempDevice
            self.commandQueue = tempCommandQueue
            self.pipelineState = nil
            super.init()
            return
        }
        print("✅ vertex_main loaded")
        logToFile("✅ vertex_main loaded")

        // Step 5: Load fragment function
        guard let fragmentFunction = library.makeFunction(name: "fragment_main") else {
            print("❌ Failed to load fragment_main function")
            logToFile("❌ fragment_main function not found")
            self.device = tempDevice
            self.commandQueue = tempCommandQueue
            self.pipelineState = nil
            super.init()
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
            self.isEnabled = true
            print("✅ Metal renderer initialized successfully")
            logToFile("✅ Metal renderer fully initialized")
        } catch {
            print("⚠️ Failed to create Metal pipeline state: \(error)")
            logToFile("⚠️ Pipeline creation failed: \(error.localizedDescription)")
        }

        self.device = tempDevice
        self.commandQueue = tempCommandQueue
        self.pipelineState = tempPipelineState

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
        window.backgroundColor = .clear
        // Set to .floating + 1 to appear above overlay window but below other floaters
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) + 1)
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
    }

    func show(highlights: [Highlight]) {
        guard isEnabled else {
            print("⚠️ HighlightRenderer.show() called but renderer is disabled")
            logToFile("⚠️ HighlightRenderer disabled")
            return
        }
        self.highlights = highlights
        print("✨ HighlightRenderer.show() called with \(highlights.count) highlights")
        logToFile("✨ Showing \(highlights.count) highlights")

        for (i, h) in highlights.enumerated() {
            logToFile("  H\(i): frame=\(h.frame)")
        }

        // Clean up old label windows
        for window in labelWindows {
            window.orderOut(nil)
            window.close()
        }
        labelWindows.removeAll()

        // Create label windows for highlights with labels
        for highlight in highlights where highlight.label != nil {
            let labelWindow = createLabelWindow(for: highlight)
            labelWindows.append(labelWindow)
            labelWindow.orderFront(nil)
        }

        metalView?.setNeedsDisplay(metalView!.bounds)
        highlightWindow?.orderFront(nil)
        print("   Window ordered front at level \(highlightWindow?.level.rawValue ?? -1)")
        logToFile("   Window level: \(highlightWindow?.level.rawValue ?? -1), visible: \(highlightWindow?.isVisible ?? false)")
    }

    func hide() {
        guard isEnabled else { return }
        highlightWindow?.orderOut(nil)

        // Clean up label windows
        for window in labelWindows {
            window.orderOut(nil)
            window.close()
        }
        labelWindows.removeAll()

        highlights = []
    }

    private func createLabelWindow(for highlight: Highlight) -> NSWindow {
        guard let label = highlight.label else {
            fatalError("createLabelWindow called without label")
        }

        // Position label in top-right corner of highlight
        let labelSize = CGSize(width: 50, height: 22)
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
        labelView.backgroundColor = NSColor.black.withAlphaComponent(0.8)
        labelView.font = .systemFont(ofSize: 11, weight: .bold)
        labelView.isBordered = false
        labelView.isEditable = false
        labelView.isSelectable = false
        labelView.wantsLayer = true
        labelView.layer?.cornerRadius = 4

        window.contentView = labelView

        return window
    }

    private func drawHighlights(in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        for highlight in highlights {
            // Draw border only (no connection lines)
            drawRect(highlight.frame, color: highlight.color, lineWidth: highlight.lineWidth,
                    filled: highlight.lineWidth >= 3.0, // Fill if thick border (selected)
                    in: renderEncoder, screenSize: screenSize)
        }
    }

    private func drawRect(_ rect: CGRect, color: NSColor, lineWidth: CGFloat,
                         filled: Bool, in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        guard let device = device else { return }

        // Convert rect to normalized device coordinates (-1 to 1)
        let x1 = Float((rect.minX / screenSize.width) * 2 - 1)
        let y1 = Float(1 - (rect.maxY / screenSize.height) * 2)
        let x2 = Float((rect.maxX / screenSize.width) * 2 - 1)
        let y2 = Float(1 - (rect.minY / screenSize.height) * 2)

        guard let colorComponents = color.cgColor.components, colorComponents.count >= 3 else {
            return
        }

        let r = Float(colorComponents[0])
        let g = Float(colorComponents[1])
        let b = Float(colorComponents[2])
        let a = Float(colorComponents.count > 3 ? colorComponents[3] : 1.0)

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

            let vertexBuffer = device.makeBuffer(bytes: &vertices,
                                                length: vertices.count * MemoryLayout<Float>.size,
                                                options: [])

            renderEncoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
            renderEncoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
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

        let vertexBuffer = device.makeBuffer(bytes: &vertices,
                                            length: vertices.count * MemoryLayout<Float>.size,
                                            options: [])

        renderEncoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        renderEncoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: 8)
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
