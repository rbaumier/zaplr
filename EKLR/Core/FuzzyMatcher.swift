import Foundation

struct MatchResult {
    let text: String
    let score: Int
    let matchedIndices: [Int]
}

class FuzzyMatcher {
    func match(query: String, candidates: [String], limit: Int = 50) -> [MatchResult] {
        let startTime = CFAbsoluteTimeGetCurrent()

        guard !query.isEmpty else { return [] }

        let lowercaseQuery = query.lowercased()
        var results: [MatchResult] = []

        for candidate in candidates {
            if let (score, indices) = calculateScore(query: lowercaseQuery, candidate: candidate.lowercased(), originalCandidate: candidate) {
                // Early exit if score too low and we have enough results
                if results.count >= limit {
                    if let minScore = results.map({ $0.score }).min(), score < minScore {
                        continue
                    }
                }

                results.append(MatchResult(text: candidate, score: score, matchedIndices: indices))

                // Keep only top N results
                if results.count > limit {
                    results.sort { $0.score > $1.score }
                    results = Array(results.prefix(limit))
                }
            }
        }

        let sortedResults = results.sorted { $0.score > $1.score }

        let timeElapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
        if timeElapsed > 16 {
            print("⚠️ Fuzzy match took \(timeElapsed)ms (target: <16ms) for \(candidates.count) candidates")
        }

        return sortedResults
    }

    private func calculateScore(query: String, candidate: String, originalCandidate: String) -> (Int, [Int])? {
        var score = 0
        var queryIndex = query.startIndex
        var matchedIndices: [Int] = []
        var candidateIndex = 0
        var previousWasMatch = false

        for char in candidate {
            if queryIndex < query.endIndex && char == query[queryIndex] {
                // Base score
                score += 10

                // Bonus for consecutive matches
                if previousWasMatch {
                    score += 5
                }

                // Bonus for match at start
                if candidateIndex == 0 {
                    score += 15
                }

                // Bonus for camelCase match (uppercase in original)
                let originalIndex = originalCandidate.index(originalCandidate.startIndex, offsetBy: candidateIndex)
                if originalCandidate[originalIndex].isUppercase {
                    score += 10
                }

                matchedIndices.append(candidateIndex)
                queryIndex = query.index(after: queryIndex)
                previousWasMatch = true
            } else {
                previousWasMatch = false
            }
            candidateIndex += 1
        }

        // All query chars must match
        guard queryIndex == query.endIndex else { return nil }

        // Penalty for length (shorter matches rank higher)
        score -= (candidate.count - query.count)

        return (score, matchedIndices)
    }
}
