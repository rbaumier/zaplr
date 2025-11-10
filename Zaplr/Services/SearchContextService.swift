import Foundation
import AppKit

// FFI types for contextual search
struct Rect {
    var x: Double
    var y: Double
    var width: Double
    var height: Double
}

struct MatchResult {
    var candidate_index: UInt32
    var score: Int32
}

// FFI function declaration
@_silgen_name("search_with_context")
func search_with_context(
    _ query: UnsafePointer<CChar>?,
    _ candidates: UnsafePointer<UnsafePointer<CChar>?>?,
    _ candidates_len: Int,
    _ rects: UnsafePointer<Rect>?,
    _ rects_len: Int,
    _ focused_indices: UnsafePointer<Int>?,
    _ focused_indices_len: Int,
    _ results_out: UnsafeMutablePointer<MatchResult>?,
    _ results_capacity: Int
) -> Int

/// Service for managing contextual parent-child search
class SearchContextService {
    struct SearchSegment {
        let query: String
        let focusedIndex: Int
        let focusedElement: UIElement?
    }

    private var segments: [SearchSegment] = []
    private var allElements: [UIElement] = []

    /// Check if we're in contextual mode (has space in query)
    func isContextual(query: String) -> Bool {
        return query.contains(" ")
    }

    /// Parse query into segments
    func parseSegments(from query: String) -> [String] {
        return query.split(separator: " ").map(String.init)
    }

    /// Perform contextual search using Rust FFI
    func searchContextual(
        query: String,
        elements: [UIElement],
        focusedIndices: [Int]
    ) -> [UIElement] {
        self.allElements = elements

        // Convert strings to C strings
        guard let queryCString = query.cString(using: .utf8) else {
            return []
        }

        // Build array of C strings for candidates
        let candidateCStrings: [[CChar]] = elements.map { element in
            (element.text ?? "").cString(using: .utf8) ?? []
        }

        // Convert rects
        let rects = elements.map { element in
            Rect(
                x: element.frame.origin.x,
                y: element.frame.origin.y,
                width: element.frame.size.width,
                height: element.frame.size.height
            )
        }

        // Prepare results buffer
        var results = Array(repeating: MatchResult(candidate_index: 0, score: 0), count: elements.count)

        // Call Rust FFI with proper pointer handling
        let matchCount = queryCString.withUnsafeBufferPointer { queryPtr in
            // Create array of pointers to C strings
            let candidatePtrs: [UnsafePointer<CChar>?] = candidateCStrings.map { cstring in
                cstring.withUnsafeBufferPointer { $0.baseAddress }
            }

            return candidatePtrs.withUnsafeBufferPointer { ptrsBuffer in
                rects.withUnsafeBufferPointer { rectsPtr in
                    focusedIndices.withUnsafeBufferPointer { indicesPtr in
                        results.withUnsafeMutableBufferPointer { resultsPtr in
                            search_with_context(
                                queryPtr.baseAddress,
                                ptrsBuffer.baseAddress,
                                candidateCStrings.count,
                                rectsPtr.baseAddress,
                                rects.count,
                                indicesPtr.baseAddress,
                                focusedIndices.count,
                                resultsPtr.baseAddress,
                                results.count
                            )
                        }
                    }
                }
            }
        }

        // Convert results back to UIElements
        let matchedElements = (0..<matchCount).compactMap { i -> UIElement? in
            let index = Int(results[i].candidate_index)
            guard index < elements.count else { return nil }
            return elements[index]
        }

        return matchedElements
    }

    /// Get the current parent element (if in contextual mode)
    func getParentElement() -> UIElement? {
        guard segments.count > 0 else { return nil }
        return segments[segments.count - 1].focusedElement
    }

    /// Update segments based on current query and focused element
    func updateSegments(query: String, focusedElement: UIElement?, focusedIndex: Int) {
        let parts = parseSegments(from: query)

        // Rebuild segments array
        segments = parts.enumerated().map { (index, part) in
            SearchSegment(
                query: part,
                focusedIndex: index == parts.count - 1 ? focusedIndex : 0,
                focusedElement: index == parts.count - 1 ? focusedElement : nil
            )
        }
    }
}
