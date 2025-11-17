import Foundation
import AppKit
import Combine

// FFI types for contextual search
struct ContextRect {
    var x: Double
    var y: Double
    var width: Double
    var height: Double
}

struct ContextMatchResult {
    var candidate_index: UInt32
    var score: Int32
}

// FFI function declaration
@_silgen_name("search_with_context")
func search_with_context(
    _ query: UnsafePointer<CChar>?,
    _ candidates: UnsafePointer<UnsafePointer<CChar>?>?,
    _ candidates_len: Int,
    _ rects: UnsafePointer<ContextRect>?,
    _ rects_len: Int,
    _ focused_indices: UnsafePointer<Int>?,
    _ focused_indices_len: Int,
    _ results_out: UnsafeMutablePointer<ContextMatchResult>?,
    _ results_capacity: Int
) -> Int

/// Service responsible for element extraction and fuzzy matching
class ElementSearchService {
    private let coordinator: ExtractionCoordinator
    private let matcher: FuzzyMatcher

    // Dual cache: separate caches per filter mode for instant switching
    private var cachedElementsAll: [UIElement] = []
    private var cachedElementsInput: [UIElement] = []

    // Active cache pointer - points to current filter mode's cache
    var allElements: [UIElement] = []
    var shortcutStartIndex: Int = 0

    init(coordinator: ExtractionCoordinator) {
        self.coordinator = coordinator
        self.matcher = FuzzyMatcher()
    }

    /// Extract and filter elements for target app
    func extractAndFilter(targetApp: NSRunningApplication?, filterMode: FilterMode = .all) async -> Result<FilteredExtractionResult, AccessibilityError> {
        debugLog("🔍 ElementSearchService.extractAndFilter() called for app: \(targetApp?.bundleIdentifier ?? "nil"), filterMode: \(filterMode.rawValue)")
        let result = await coordinator.extractAndFilter(targetApp: targetApp, filterMode: filterMode)

        if case .success(let filtered) = result {
            // Apply filter mode to extracted elements
            let filteredElements = filtered.elements.filter { element in
                filterMode.shouldShow(element: element)
            }

            debugLog("🔍 ElementSearchService: Got \(filtered.elements.count) elements from coordinator, filtered to \(filteredElements.count)")

            // Log first 3 element titles for debugging
            let sampleTitles = filteredElements.prefix(3).map { $0.title }
            debugLog("🔍 Sample elements: \(sampleTitles)")

            // Save to appropriate cache AND set as active
            if filterMode == .all {
                self.cachedElementsAll = filteredElements
                self.allElements = self.cachedElementsAll
                debugLog("🔍 Updated cachedElementsAll and allElements with \(filteredElements.count) elements")
            } else {
                self.cachedElementsInput = filteredElements
                self.allElements = self.cachedElementsInput
                debugLog("🔍 Updated cachedElementsInput and allElements with \(filteredElements.count) elements")
            }

            self.shortcutStartIndex = filtered.startIndex
            debugLog("🔍 ElementSearchService: Applied filterMode.\(filterMode.rawValue), \(filtered.elements.count) -> \(filteredElements.count) elements, cached")
        } else {
            debugLog("❌ ElementSearchService: Extraction failed with error")
        }

        return result
    }

    /// Extract with retry logic
    func extractAndFilterWithRetry(targetApp: NSRunningApplication?, filterMode: FilterMode = .all, retryConfig: RetryConfig = .default) async -> Result<FilteredExtractionResult, AccessibilityError> {
        let result = await coordinator.extractAndFilterWithRetry(targetApp: targetApp, retryConfig: retryConfig, filterMode: filterMode)

        if case .success(let filtered) = result {
            // Apply filter mode to extracted elements
            let filteredElements = filtered.elements.filter { element in
                filterMode.shouldShow(element: element)
            }

            // Save to appropriate cache AND set as active
            if filterMode == .all {
                self.cachedElementsAll = filteredElements
                self.allElements = self.cachedElementsAll
            } else {
                self.cachedElementsInput = filteredElements
                self.allElements = self.cachedElementsInput
            }

            self.shortcutStartIndex = filtered.startIndex
            debugLog("🔍 ElementSearchService: Applied filterMode.\(filterMode.rawValue), \(filtered.elements.count) -> \(filteredElements.count) elements, cached")
        }

        return result
    }

    /// Search elements with fuzzy matching (with contextual support)
    func search(query: String, limit: Int = 50, focusedIndex: Int = 0) -> [SearchResult] {
        if query.isEmpty {
            // Return all elements
            return allElements.map { element in
                SearchResult(element: element, score: 100, matchedIndices: [])
            }
        } else if query.contains(" ") {
            // Contextual search using Rust
            debugLog("🔍 Swift: Contextual search triggered with query='\(query)' (length=\(query.count))")
            let matchedElements = searchContextual(
                query: query,
                elements: allElements,
                focusedIndices: [focusedIndex]
            )

            // Convert to SearchResult
            return matchedElements.prefix(limit).map { element in
                SearchResult(element: element, score: 100, matchedIndices: [])
            }
        } else {
            // Normal fuzzy matching with tiebreaker (done in Rust)
            // Use title only (not searchableText) so elements with same title get same score
            let candidates = allElements.map { $0.title }
            let rects = allElements.map { $0.frame }
            let matches = matcher.match(query: query, candidates: candidates, rects: rects, limit: limit)

            // DEBUG: Log top 10 fuzzy match results
            debugLog("🔍 Fuzzy search for '\(query)' - Top \(min(10, matches.count)) results:")
            for (idx, match) in matches.prefix(10).enumerated() {
                let element = allElements.first { $0.title == match.text }
                debugLog("   [\(idx)] score=\(match.score) title='\(match.text)' isStaticText=\(element?.isStaticText ?? false)")
            }

            var usedIndices = Set<Int>()
            return matches.compactMap { matchResult in
                for (index, element) in allElements.enumerated() {
                    if !usedIndices.contains(index) && element.title == matchResult.text {
                        // Filter out static text in normal search (keep them only for contextual search)
                        // Static text can be used as parent in "text child" queries, but not shown in direct results
                        if element.isStaticText {
                            continue
                        }

                        usedIndices.insert(index)
                        return SearchResult(element: element, score: matchResult.score, matchedIndices: matchResult.matchedIndices)
                    }
                }
                return nil
            }
        }
    }

    /// Perform contextual search using Rust FFI
    private func searchContextual(
        query: String,
        elements: [UIElement],
        focusedIndices: [Int]
    ) -> [UIElement] {
        // DEBUG: Log all elements to JSON for offline analysis
        // logElementsToJSON(query: query, elements: elements, focusedIndices: focusedIndices)

        // Convert strings to C strings
        guard let queryCString = query.cString(using: .utf8) else {
            return []
        }

        // DEBUG: Log the C string to verify it's correct
        let queryCStringDebug = queryCString.withUnsafeBufferPointer { ptr in
            if let baseAddr = ptr.baseAddress {
                return String(cString: baseAddr)
            }
            return "nil"
        }
        debugLog("🔍 Swift: queryCString = '\(queryCStringDebug)' (bytes: \(queryCString))")

        // Build array of C strings for candidates
        let candidateCStrings: [[CChar]] = elements.map { element in
            element.title.cString(using: .utf8) ?? []
        }

        // Convert rects
        let rects = elements.map { element in
            ContextRect(
                x: element.frame.origin.x,
                y: element.frame.origin.y,
                width: element.frame.size.width,
                height: element.frame.size.height
            )
        }

        // Prepare results buffer
        var results = Array(repeating: ContextMatchResult(candidate_index: 0, score: 0), count: elements.count)

        // Call Rust FFI - CRITICAL: Keep all C strings in scope during the entire call
        // Pattern copied from RustBridge.swift (lines 238-274) which works correctly
        let matchCount = queryCString.withUnsafeBufferPointer { queryPtr in
            // Create array of pointers - must be created INSIDE a scope where candidateCStrings is alive
            var ptrs: [UnsafePointer<CChar>?] = candidateCStrings.map { cstr in
                cstr.withUnsafeBufferPointer { $0.baseAddress }
            }

            return ptrs.withUnsafeMutableBufferPointer { candidatesPtr in
                results.withUnsafeMutableBufferPointer { resultsBuffer in
                    rects.withUnsafeBufferPointer { rectsPtr in
                        focusedIndices.withUnsafeBufferPointer { indicesPtr in
                            search_with_context(
                                queryPtr.baseAddress!,
                                candidatesPtr.baseAddress!,
                                candidateCStrings.count,
                                rectsPtr.baseAddress,
                                rects.count,
                                indicesPtr.baseAddress,
                                focusedIndices.count,
                                resultsBuffer.baseAddress!,
                                resultsBuffer.count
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

    /// Log all elements to JSON for offline analysis
    private func logElementsToJSON(query: String, elements: [UIElement], focusedIndices: [Int]) {
        let logData: [String: Any] = [
            "query": query,
            "focusedIndices": focusedIndices,
            "timestamp": Date().timeIntervalSince1970,
            "elements": elements.enumerated().map { (index, element) in
                [
                    "index": index,
                    "title": element.title,
                    "role": element.role,
                    "frame": [
                        "x": element.frame.origin.x,
                        "y": element.frame.origin.y,
                        "width": element.frame.width,
                        "height": element.frame.height
                    ],
                    "isFromMainContent": element.isFromMainContent
                ]
            }
        ]

        do {
            let jsonData = try JSONSerialization.data(withJSONObject: logData, options: [.prettyPrinted, .sortedKeys])
            let logPath = "/tmp/zaplr-elements-\(Int(Date().timeIntervalSince1970)).json"
            try jsonData.write(to: URL(fileURLWithPath: logPath))
            debugLog("📝 Logged \(elements.count) elements to \(logPath)")
        } catch {
            debugLog("❌ Failed to log elements: \(error)")
        }
    }

    /// Switch to filter mode using cache if available
    /// Returns true if cache hit (instant), false if extraction needed
    func switchToFilterMode(_ mode: FilterMode) -> Bool {
        if mode == .all && !cachedElementsAll.isEmpty {
            allElements = cachedElementsAll
            debugLog("⚡ Cache hit for .all mode (\(cachedElementsAll.count) elements)")
            return true
        } else if mode == .input && !cachedElementsInput.isEmpty {
            allElements = cachedElementsInput
            debugLog("⚡ Cache hit for .input mode (\(cachedElementsInput.count) elements)")
            return true
        }

        // Cache miss - clear allElements to prevent flash
        allElements = []
        debugLog("❌ Cache miss for .\(mode.rawValue) mode - extraction needed")
        return false
    }

    /// Invalidate both caches (called on app change or manual rescan)
    func invalidateCache() {
        cachedElementsAll = []
        cachedElementsInput = []
        allElements = []
        coordinator.invalidateCache()
        debugLog("🗑️ Both caches invalidated (all + input)")
    }
}
