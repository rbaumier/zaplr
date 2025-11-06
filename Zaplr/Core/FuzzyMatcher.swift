import Foundation

struct MatchResult {
    let text: String
    let score: Int
    let matchedIndices: [Int]
}

class FuzzyMatcher {
    func match(query: String, candidates: [String], rects: [CGRect]? = nil, limit: Int = 50) -> [MatchResult] {
        let startTime = CFAbsoluteTimeGetCurrent()

        guard !query.isEmpty else { return [] }

        // Call Rust hybrid fuzzy matcher (skim + levenshtein) with tiebreaker support
        // Normalization is done in Rust for maximum performance
        let rustResults = RustFuzzyMatcher.fuzzyMatch(
            query: query,
            candidates: candidates,
            rects: rects,
            limit: limit
        )

        // Convert Rust results to MatchResult
        // Note: matchedIndices is empty for v1 (simplification)
        // The highlighting will show the full text without specific char highlights
        let results = rustResults.map { result in
            MatchResult(
                text: candidates[result.index],
                score: result.score,
                matchedIndices: [] // TODO v2: calculate matched indices
            )
        }

        let timeElapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
        if timeElapsed > 16 {
            print("⚠️ Fuzzy match took \(timeElapsed)ms (target: <16ms) for \(candidates.count) candidates")
        }

        return results
    }

    // Old Swift implementation removed - now using Rust hybrid matcher
    // (skim + levenshtein) for much better typo tolerance and performance
}
