import Metal
import MetalKit
import AppKit

class HighlightRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState

    private var highlightWindow: NSWindow?
    private var metalView: MTKView?

    private var highlights: [Highlight] = []
    private var lastFrameTime: CFAbsoluteTime = 0
    private var frameCount = 0

    struct Highlight {
        let frame: CGRect
        let color: NSColor
        let lineWidth: CGFloat
        let connectionStart: CGPoint
        let connectionEnd: CGPoint
    }

    override init() {
        // Initialize Metal
        guard let device = MTLCreateSystemDefaultDevice(),
              let commandQueue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else {
            fatalError("Metal not supported or failed to initialize")
        }

        self.device = device
        self.commandQueue = commandQueue

        // Create pipeline
        let pipelineDescriptor = MTLRenderPipelineDescriptor()
        pipelineDescriptor.vertexFunction = library.makeFunction(name: "vertex_main")
        pipelineDescriptor.fragmentFunction = library.makeFunction(name: "fragment_main")
        pipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

        // Enable blending for transparency
        pipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
        pipelineDescriptor.colorAttachments[0].rgbBlendOperation = .add
        pipelineDescriptor.colorAttachments[0].alphaBlendOperation = .add
        pipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        pipelineDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        pipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        pipelineDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        do {
            self.pipelineState = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
        } catch {
            fatalError("Failed to create pipeline state: \(error)")
        }

        super.init()
        setupWindow()
    }

    private func setupWindow() {
        guard let screen = NSScreen.main else { return }

        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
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
    }

    func show(highlights: [Highlight]) {
        self.highlights = highlights
        metalView?.setNeedsDisplay(metalView!.bounds)
        highlightWindow?.orderFront(nil)
    }

    func hide() {
        highlightWindow?.orderOut(nil)
        highlights = []
    }

    private func drawHighlights(in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        for highlight in highlights {
            // Draw border
            drawRect(highlight.frame, color: highlight.color, lineWidth: highlight.lineWidth,
                    in: renderEncoder, screenSize: screenSize)

            // Draw connection line
            drawLine(from: highlight.connectionStart, to: highlight.connectionEnd,
                    color: highlight.color, lineWidth: highlight.lineWidth,
                    in: renderEncoder, screenSize: screenSize)
        }
    }

    private func drawRect(_ rect: CGRect, color: NSColor, lineWidth: CGFloat,
                         in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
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

        // Draw four lines for rectangle border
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
