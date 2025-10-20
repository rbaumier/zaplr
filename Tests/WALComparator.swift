import Foundation

/// Compares actual events from WAL (Write-Ahead Log) with expected scenario actions
class WALComparator {
    struct ComparisonResult {
        let passed: Bool
        let failures: [Failure]
        let summary: String

        struct Failure {
            let action: Action
            let reason: String
            let actualEvents: [Event]
        }
    }

    struct Event {
        let name: String
        let data: [String: Any]
        let timestamp: String

        init?(jsonLine: String) {
            guard let data = jsonLine.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let event = json["event"] as? String,
                  let timestamp = json["timestamp"] as? String else {
                return nil
            }

            self.name = event
            self.data = json
            self.timestamp = timestamp
        }
    }

    /// Compare WAL events against scenario actions
    static func compare(walPath: String, scenario: Scenario) -> ComparisonResult {
        // Read WAL file
        guard let walContents = try? String(contentsOfFile: walPath, encoding: .utf8) else {
            return ComparisonResult(
                passed: false,
                failures: [],
                summary: "❌ Failed to read WAL file: \(walPath)"
            )
        }

        // Parse events
        let events = walContents
            .split(separator: "\n")
            .compactMap { Event(jsonLine: String($0)) }

        if events.isEmpty {
            return ComparisonResult(
                passed: false,
                failures: [],
                summary: "❌ No events found in WAL"
            )
        }

        // Verify each action
        var failures: [ComparisonResult.Failure] = []
        var eventIndex = 0

        for action in scenario.actions {
            // Skip non-verification actions
            guard isVerificationAction(action) else {
                continue
            }

            // Find matching events
            let relevantEvents = Array(events[eventIndex..<events.count])

            if let failure = verify(action: action, against: relevantEvents) {
                failures.append(failure)
            } else {
                // Advance event index to skip processed events
                eventIndex = min(eventIndex + 1, events.count)
            }
        }

        let passed = failures.isEmpty
        let summary = passed
            ? "✅ All \(scenario.actions.filter { isVerificationAction($0) }.count) verification actions passed"
            : "❌ \(failures.count) verification action(s) failed"

        return ComparisonResult(passed: passed, failures: failures, summary: summary)
    }

    /// Check if an action is a verification action
    private static func isVerificationAction(_ action: Action) -> Bool {
        switch action {
        case .verifyOverlayShown, .verifyOverlayHidden, .verifyElementCount, .verifySearchResults:
            return true
        default:
            return false
        }
    }

    /// Verify a single action against events
    private static func verify(action: Action, against events: [Event]) -> ComparisonResult.Failure? {
        switch action {
        case .verifyOverlayShown(let expectedCount):
            // Look for overlay_shown event
            guard let overlayEvent = events.first(where: { $0.name == "overlay_shown" }) else {
                return ComparisonResult.Failure(
                    action: action,
                    reason: "No 'overlay_shown' event found",
                    actualEvents: events
                )
            }

            if let expected = expectedCount,
               let actual = overlayEvent.data["elements_count"] as? Int,
               actual != expected {
                return ComparisonResult.Failure(
                    action: action,
                    reason: "Expected \(expected) elements, but got \(actual)",
                    actualEvents: [overlayEvent]
                )
            }

            return nil

        case .verifyOverlayHidden:
            // Look for overlay_hidden event
            guard events.contains(where: { $0.name == "overlay_hidden" }) else {
                return ComparisonResult.Failure(
                    action: action,
                    reason: "No 'overlay_hidden' event found",
                    actualEvents: events
                )
            }
            return nil

        case .verifyElementCount(let expectedCount):
            // Look for extraction_completed event
            guard let extractionEvent = events.first(where: { $0.name == "extraction_completed" }) else {
                return ComparisonResult.Failure(
                    action: action,
                    reason: "No 'extraction_completed' event found",
                    actualEvents: events
                )
            }

            if let actual = extractionEvent.data["elements_count"] as? Int,
               actual != expectedCount {
                return ComparisonResult.Failure(
                    action: action,
                    reason: "Expected \(expectedCount) elements, but extracted \(actual)",
                    actualEvents: [extractionEvent]
                )
            }

            return nil

        case .verifySearchResults(let expectedCount):
            // Look for search_query_changed event
            guard let searchEvent = events.first(where: { $0.name == "search_query_changed" }) else {
                return ComparisonResult.Failure(
                    action: action,
                    reason: "No 'search_query_changed' event found",
                    actualEvents: events
                )
            }

            if let actual = searchEvent.data["results_count"] as? Int,
               actual != expectedCount {
                return ComparisonResult.Failure(
                    action: action,
                    reason: "Expected \(expectedCount) search results, but got \(actual)",
                    actualEvents: [searchEvent]
                )
            }

            return nil

        default:
            return nil
        }
    }

    /// Format comparison result for display
    static func formatResult(_ result: ComparisonResult) -> String {
        var output = result.summary + "\n"

        if !result.failures.isEmpty {
            output += "\nFailures:\n"
            output += String(repeating: "=", count: 80) + "\n"

            for (index, failure) in result.failures.enumerated() {
                output += "\n\(index + 1). \(failure.action.description)\n"
                output += "   Reason: \(failure.reason)\n"

                if !failure.actualEvents.isEmpty {
                    output += "   Actual events:\n"
                    for event in failure.actualEvents.prefix(3) {
                        output += "     - [\(event.name)] at \(event.timestamp)\n"
                    }
                }
            }
        }

        return output
    }
}
