import Foundation

// ============================================================================
// Fuzzy Matcher FFI
// ============================================================================

struct RustMatchResult {
    let candidateIndex: UInt32
    let score: Int32
}

struct RustRect {
    let x: Double
    let y: Double
    let width: Double
    let height: Double
}

@_silgen_name("fuzzy_match_hybrid")
func fuzzy_match_hybrid(
    _ query: UnsafePointer<CChar>,
    _ candidates: UnsafePointer<UnsafePointer<CChar>?>,
    _ candidatesLen: Int,
    _ rects: UnsafePointer<RustRect>?,
    _ rectsLen: Int,
    _ resultsOut: UnsafeMutablePointer<RustMatchResult>,
    _ resultsCapacity: Int
) -> Int

// Swift wrapper for Rust fuzzy matcher
class RustFuzzyMatcher {
    /// Fuzzy match using Rust hybrid algorithm (skim + levenshtein) with tiebreaker
    /// - Parameters:
    ///   - query: Search query
    ///   - candidates: Array of candidate strings
    ///   - rects: Optional array of CGRect for tiebreaker (larger area wins ties)
    ///   - limit: Maximum number of results (default 50)
    /// - Returns: Array of (index, score) tuples, sorted by score (best first)
    static func fuzzyMatch(
        query: String,
        candidates: [String],
        rects: [CGRect]? = nil,
        limit: Int = 50
    ) -> [(index: Int, score: Int)] {
        // Early exit for empty query or candidates
        guard !query.isEmpty, !candidates.isEmpty else {
            return []
        }

        // Convert query to C string
        guard let queryC = query.cString(using: .utf8) else {
            return []
        }

        // SWIFT ALLOCATES THE BUFFER for results
        // This is the "client allocates, library fills" pattern
        var resultsBuffer = [RustMatchResult](
            repeating: RustMatchResult(candidateIndex: 0, score: 0),
            count: limit
        )

        // Convert candidates to C strings and call FFI
        // Keep all C strings in scope during the call
        var candidatesC: [[CChar]] = []
        for candidate in candidates {
            if let cstr = candidate.cString(using: .utf8) {
                candidatesC.append(cstr)
            } else {
                return [] // Conversion failed
            }
        }

        // Convert CGRect to RustRect if provided
        let rustRects = rects?.map { rect in
            RustRect(x: rect.origin.x, y: rect.origin.y, width: rect.width, height: rect.height)
        }

        // Create array of pointers
        let numResults = candidatesC.withUnsafeBufferPointer { candidatesBuffer in
            var ptrs: [UnsafePointer<CChar>?] = candidatesBuffer.map { cstr in
                cstr.withUnsafeBufferPointer { $0.baseAddress }
            }

            return queryC.withUnsafeBufferPointer { queryPtr in
                ptrs.withUnsafeMutableBufferPointer { candidatesPtr in
                    resultsBuffer.withUnsafeMutableBufferPointer { resultsPtr in
                        if let rustRects = rustRects {
                            // Call with rects for tiebreaker
                            return rustRects.withUnsafeBufferPointer { rectsPtr in
                                fuzzy_match_hybrid(
                                    queryPtr.baseAddress!,
                                    candidatesPtr.baseAddress!,
                                    candidates.count,
                                    rectsPtr.baseAddress,
                                    rustRects.count,
                                    resultsPtr.baseAddress!,
                                    limit
                                )
                            }
                        } else {
                            // Call without rects (backward compatible)
                            return fuzzy_match_hybrid(
                                queryPtr.baseAddress!,
                                candidatesPtr.baseAddress!,
                                candidates.count,
                                nil,
                                0,
                                resultsPtr.baseAddress!,
                                limit
                            )
                        }
                    }
                }
            }
        }

        // Convert Rust results to Swift tuples
        return resultsBuffer
            .prefix(numResults)
            .map { (index: Int($0.candidateIndex), score: Int($0.score)) }
    }
}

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
