import Foundation

struct MatchResult {
    let text: String
    let score: Int
    let matchedIndices: [Int]
}

class FuzzyMatcher {
    func match(query: String, candidates: [String]) -> [MatchResult] {
        guard !query.isEmpty else { return [] }

        let lowercaseQuery = query.lowercased()
        var results: [MatchResult] = []

        for candidate in candidates {
            if let (score, indices) = calculateScore(query: lowercaseQuery, candidate: candidate.lowercased(), originalCandidate: candidate) {
                results.append(MatchResult(text: candidate, score: score, matchedIndices: indices))
            }
        }

        return results.sorted { $0.score > $1.score }
    }

    private func calculateScore(query: String, candidate: String, originalCandidate: String) -> (Int, [Int])? {
        var score = 0
        var queryIndex = query.startIndex
        var matchedIndices: [Int] = []
        var candidateIndex = 0

        for char in candidate {
            if queryIndex < query.endIndex && char == query[queryIndex] {
                // Bonus for consecutive matches
                let consecutiveBonus = matchedIndices.last == candidateIndex - 1 ? 5 : 0
                // Bonus for match at start
                let startBonus = candidateIndex == 0 ? 10 : 0

                score += 10 + consecutiveBonus + startBonus
                matchedIndices.append(candidateIndex)
                queryIndex = query.index(after: queryIndex)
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
