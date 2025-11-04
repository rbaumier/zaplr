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
    func extractAndFilter(targetApp: NSRunningApplication?) async -> Result<FilteredExtractionResult, AccessibilityError> {
        let result = await coordinator.extractAndFilter(targetApp: targetApp)

        if case .success(let filtered) = result {
            self.allElements = filtered.elements
            self.shortcutStartIndex = filtered.startIndex
        }

        return result
    }

    /// Extract with retry logic
    func extractAndFilterWithRetry(targetApp: NSRunningApplication?, retryConfig: RetryConfig = .default) async -> Result<FilteredExtractionResult, AccessibilityError> {
        let result = await coordinator.extractAndFilterWithRetry(targetApp: targetApp, retryConfig: retryConfig)

        if case .success(let filtered) = result {
            self.allElements = filtered.elements
            self.shortcutStartIndex = filtered.startIndex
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
            // Fuzzy matching
            let candidates = allElements.map { $0.searchableText }
            let matches = matcher.match(query: query, candidates: candidates, limit: limit)

            var usedIndices = Set<Int>()
            return matches.compactMap { matchResult in
                for (index, element) in allElements.enumerated() {
                    if !usedIndices.contains(index) && element.searchableText == matchResult.text {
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
