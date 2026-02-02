import Foundation

// ============================================================================
// Label Placement FFI
// ============================================================================

struct LabelInputC {
    let anchorX: Double
    let anchorY: Double
    let iconWidth: Double
    let iconHeight: Double
    let labelWidth: Double
    let labelHeight: Double
    let textPtr: UnsafePointer<UInt8>
    let textLen: Int
}

struct LabelPositionC {
    let x: Double
    let y: Double
    let is_default_position: Bool
}

struct LabelPosition {
    let point: CGPoint
    let isDefaultPosition: Bool
}

@_silgen_name("zaplr_label_placer_create")
func zaplr_label_placer_create(_ screenWidth: Double, _ screenHeight: Double) -> OpaquePointer?

@_silgen_name("zaplr_label_placer_add")
func zaplr_label_placer_add(_ placer: OpaquePointer, _ label: LabelInputC)

@_silgen_name("zaplr_label_placer_compute")
func zaplr_label_placer_compute(_ placer: OpaquePointer, _ outCount: UnsafeMutablePointer<Int>) -> UnsafeMutablePointer<LabelPositionC>?

@_silgen_name("zaplr_label_placer_free")
func zaplr_label_placer_free(_ placer: OpaquePointer)

@_silgen_name("zaplr_label_positions_free")
func zaplr_label_positions_free(_ positions: UnsafeMutablePointer<LabelPositionC>, _ count: Int)

class RustLabelPlacer {
    private var placer: OpaquePointer?
    private var labelTexts: [String] = []
    private let screenWidth: CGFloat
    private let screenHeight: CGFloat

    // Store label data for debugging
    private struct LabelData {
        let anchor: CGPoint
        let iconSize: CGSize
        let labelSize: CGSize
        let text: String
    }
    private var labelDataList: [LabelData] = []

    init(screenWidth: CGFloat, screenHeight: CGFloat) {
        self.screenWidth = screenWidth
        self.screenHeight = screenHeight
        self.placer = zaplr_label_placer_create(Double(screenWidth), Double(screenHeight))
    }

    deinit {
        if let placer = placer {
            zaplr_label_placer_free(placer)
        }
    }

    func addLabel(anchor: CGPoint, iconSize: CGSize, labelSize: CGSize, text: String) {
        guard let placer = placer else { return }

        // Store for debugging
        labelDataList.append(LabelData(anchor: anchor, iconSize: iconSize, labelSize: labelSize, text: text))

        // Keep text alive
        labelTexts.append(text)
        let textIndex = labelTexts.count - 1

        labelTexts[textIndex].withCString { cString in
            let bytes = UnsafeRawPointer(cString).assumingMemoryBound(to: UInt8.self)
            let label = LabelInputC(
                anchorX: Double(anchor.x),
                anchorY: Double(anchor.y),
                iconWidth: Double(iconSize.width),
                iconHeight: Double(iconSize.height),
                labelWidth: Double(labelSize.width),
                labelHeight: Double(labelSize.height),
                textPtr: bytes,
                textLen: text.utf8.count
            )
            zaplr_label_placer_add(placer, label)
        }
    }

    func computePositions() -> [LabelPosition] {
        guard let placer = placer else { return [] }

        #if DEBUG
        // LOG ALL INPUT DATA for debugging
        let inputData: [String: Any] = [
            "screen_width": Double(screenWidth),
            "screen_height": Double(screenHeight),
            "label_count": labelDataList.count,
            "labels": labelDataList.map { label in
                [
                    "text": label.text,
                    "anchor_x": Double(label.anchor.x),
                    "anchor_y": Double(label.anchor.y),
                    "icon_width": Double(label.iconSize.width),
                    "icon_height": Double(label.iconSize.height),
                    "label_width": Double(label.labelSize.width),
                    "label_height": Double(label.labelSize.height)
                ]
            }
        ]
        if let jsonData = try? JSONSerialization.data(withJSONObject: inputData, options: .prettyPrinted),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            try? jsonString.write(toFile: "/tmp/zaplr-rust-input.json", atomically: true, encoding: .utf8)
        }
        #endif

        var count: Int = 0
        guard let positions = zaplr_label_placer_compute(placer, &count) else {
            return []
        }

        var result: [LabelPosition] = []
        for i in 0..<count {
            let pos = positions[i]
            result.append(LabelPosition(
                point: CGPoint(x: pos.x, y: pos.y),
                isDefaultPosition: pos.is_default_position
            ))
        }

        zaplr_label_positions_free(positions, count)
        return result
    }
}
