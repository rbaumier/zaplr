import Foundation
import AppKit
import Combine

/// Service responsible for element extraction and fuzzy matching
class ElementSearchService {
    private let coordinator: ExtractionCoordinator
    private let matcher: FuzzyMatcher

    var allElements: [UIElement] = []
    var shortcutStartIndex: Int = 0

    init(coordinator: ExtractionCoordinator) {
        self.coordinator = coordinator
        self.matcher = FuzzyMatcher()
    }

    /// Extract and filter elements for target app
    func extractAndFilter(targetApp: NSRunningApplication?, filterMode: FilterMode = .all) async -> Result<FilteredExtractionResult, AccessibilityError> {
        let result = await coordinator.extractAndFilter(targetApp: targetApp, filterMode: filterMode)

        if case .success(let filtered) = result {
            // Apply filter mode to extracted elements
            let filteredElements = filtered.elements.filter { element in
                filterMode.shouldShow(element: element)
            }
            self.allElements = filteredElements
            self.shortcutStartIndex = filtered.startIndex
            debugLog("🔍 ElementSearchService: Applied filterMode.\(filterMode.rawValue), \(filtered.elements.count) -> \(filteredElements.count) elements")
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
            self.allElements = filteredElements
            self.shortcutStartIndex = filtered.startIndex
            debugLog("🔍 ElementSearchService: Applied filterMode.\(filterMode.rawValue), \(filtered.elements.count) -> \(filteredElements.count) elements")
        }

        return result
    }

    /// Search elements with fuzzy matching
    func search(query: String, limit: Int = 9) -> [SearchResult] {
        if query.isEmpty {
            // Return all elements
            return allElements.map { element in
                SearchResult(element: element, score: 100, matchedIndices: [])
            }
        } else {
            // Fuzzy matching with tiebreaker (done in Rust)
            // Use title only (not searchableText) so elements with same title get same score
            let candidates = allElements.map { $0.title }
            let rects = allElements.map { $0.frame }
            let matches = matcher.match(query: query, candidates: candidates, rects: rects, limit: limit)

            var usedIndices = Set<Int>()
            return matches.compactMap { matchResult in
                for (index, element) in allElements.enumerated() {
                    if !usedIndices.contains(index) && element.title == matchResult.text {
                        usedIndices.insert(index)
                        return SearchResult(element: element, score: matchResult.score, matchedIndices: matchResult.matchedIndices)
                    }
                }
                return nil
            }
        }
    }

    /// Invalidate cache
    func invalidateCache() {
        coordinator.invalidateCache()
    }
}
