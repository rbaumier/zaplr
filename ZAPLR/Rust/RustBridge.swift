import Foundation
import ApplicationServices

// C types matching Rust FFI
struct UIElementC {
    let titlePtr: UnsafePointer<UInt8>
    let titleLen: Int
    let rolePtr: UnsafePointer<UInt8>
    let roleLen: Int
    let frameX: Double
    let frameY: Double
    let frameWidth: Double
    let frameHeight: Double
}

struct PerformanceMetrics {
    let totalTimeMs: Double
    let getWindowMs: Double
    let getChildrenMs: Double
    let parallelExtractionMs: Double
    let deduplicationMs: Double
    let elementCount: Int
    let threadCount: Int
}

enum ExtractionError: Int32 {
    case success = 0
    case invalidPid = 1
    case noWindow = 2
    case accessibilityDenied = 3
    case timeout = 4
    case unknownError = 5
}

struct ExtractionResult {
    let elements: UnsafeMutablePointer<UIElementC>
    let count: Int
    let metrics: PerformanceMetrics
    let error: ExtractionError
    let errorMessage: UnsafePointer<CChar>?
}

// FFI declarations
@_silgen_name("zaplr_extract_elements")
func zaplr_extract_elements(_ pid: Int32, _ windowId: Int32) -> UnsafeMutablePointer<ExtractionResult>

@_silgen_name("zaplr_free_result")
func zaplr_free_result(_ result: UnsafeMutablePointer<ExtractionResult>)

@_silgen_name("zaplr_test_connection")
func zaplr_test_connection() -> Int32

// Fuzzy matcher FFI
struct RustMatchResult {
    let candidateIndex: UInt32
    let score: Int32
}

@_silgen_name("fuzzy_match_hybrid")
func fuzzy_match_hybrid(
    _ query: UnsafePointer<CChar>,
    _ candidates: UnsafePointer<UnsafePointer<CChar>?>,
    _ candidatesLen: Int,
    _ resultsOut: UnsafeMutablePointer<RustMatchResult>,
    _ resultsCapacity: Int
) -> Int

// Error type for Rust extraction
struct RustExtractionError: Error {
    let message: String
}

// Swift wrapper
class RustExtractor {
    func testConnection() -> Bool {
        let result = zaplr_test_connection()
        debugLog("🦀 Rust test connection: \(result)")
        return result == 42
    }

    func extract(pid: Int32, windowId: Int32) -> Result<[UIElement], RustExtractionError> {
        let resultPtr = zaplr_extract_elements(pid, windowId)
        defer { zaplr_free_result(resultPtr) }

        let result = resultPtr.pointee

        // Check for errors
        guard result.error == .success else {
            let errorMsg: String
            if let errPtr = result.errorMessage {
                errorMsg = String(cString: errPtr)
            } else {
                errorMsg = "Unknown error"
            }
            return .failure(RustExtractionError(message: errorMsg))
        }

        // Convert C elements to Swift
        let elements = UnsafeBufferPointer(start: result.elements, count: result.count)
        let uiElements = elements.map { elementC in
            let title = String(
                bytes: UnsafeBufferPointer(start: elementC.titlePtr, count: elementC.titleLen),
                encoding: .utf8
            ) ?? ""

            let role = String(
                bytes: UnsafeBufferPointer(start: elementC.rolePtr, count: elementC.roleLen),
                encoding: .utf8
            ) ?? ""

            let frame = CGRect(
                x: elementC.frameX,
                y: elementC.frameY,
                width: elementC.frameWidth,
                height: elementC.frameHeight
            )

            // axElement will be nil for Rust extraction
            // Swift extraction will still provide axElement for clicking
            return UIElement(title: title, role: role, frame: frame, axElement: nil)
        }

        // Log metrics
        logMetrics(result.metrics)

        return .success(uiElements)
    }

    private func logMetrics(_ m: PerformanceMetrics) {
        debugLog("┌─────────────────────────────────────────────────┐")
        debugLog("│ 🦀 Rust Extraction Metrics                      │")
        debugLog("├─────────────────────────────────────────────────┤")
        debugLog("│ Total time:        \(String(format: "%8.1f", m.totalTimeMs)) ms                │")
        debugLog("│   Get window:      \(String(format: "%8.1f", m.getWindowMs)) ms (\(String(format: "%5.1f", m.getWindowMs / m.totalTimeMs * 100.0))%)      │")
        debugLog("│   Get children:    \(String(format: "%8.1f", m.getChildrenMs)) ms (\(String(format: "%5.1f", m.getChildrenMs / m.totalTimeMs * 100.0))%)      │")
        debugLog("│   Extraction:      \(String(format: "%8.1f", m.parallelExtractionMs)) ms (\(String(format: "%5.1f", m.parallelExtractionMs / m.totalTimeMs * 100.0))%)      │")
        debugLog("│   Deduplication:   \(String(format: "%8.1f", m.deduplicationMs)) ms (\(String(format: "%5.1f", m.deduplicationMs / m.totalTimeMs * 100.0))%)      │")
        debugLog("├─────────────────────────────────────────────────┤")
        debugLog("│ Elements extracted: \(String(format: "%6d", m.elementCount))                      │")
        debugLog("│ Threads used:       \(String(format: "%6d", m.threadCount))                      │")
        debugLog("│ Throughput:         \(String(format: "%6.0f", Double(m.elementCount) / m.totalTimeMs * 1000.0)) elem/sec           │")
        debugLog("└─────────────────────────────────────────────────┘")
    }
}

// Swift wrapper for Rust fuzzy matcher
class RustFuzzyMatcher {
    /// Fuzzy match using Rust hybrid algorithm (skim + levenshtein)
    /// - Parameters:
    ///   - query: Search query
    ///   - candidates: Array of candidate strings
    ///   - limit: Maximum number of results (default 50)
    /// - Returns: Array of (index, score) tuples, sorted by score (best first)
    static func fuzzyMatch(
        query: String,
        candidates: [String],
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

        // Create array of pointers
        let numResults = candidatesC.withUnsafeBufferPointer { candidatesBuffer in
            var ptrs: [UnsafePointer<CChar>?] = candidatesBuffer.map { cstr in
                cstr.withUnsafeBufferPointer { $0.baseAddress }
            }

            return queryC.withUnsafeBufferPointer { queryPtr in
                ptrs.withUnsafeMutableBufferPointer { candidatesPtr in
                    resultsBuffer.withUnsafeMutableBufferPointer { resultsPtr in
                        fuzzy_match_hybrid(
                            queryPtr.baseAddress!,
                            candidatesPtr.baseAddress!,
                            candidates.count,
                            resultsPtr.baseAddress!,
                            limit
                        )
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
