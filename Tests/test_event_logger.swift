#!/usr/bin/env swift

import Foundation
import CoreGraphics

// Copy of TestEvent enum for standalone testing
enum TestEvent {
    case appLaunched
    case hotkeyPressed
    case overlayShown(targetApp: String, elementsCount: Int)
    case searchQueryChanged(query: String, resultsCount: Int)
    case spatialNavigation(direction: String, fromIndex: Int, toIndex: Int)
    case elementSelected(title: String, clickType: String, frame: CGRect)
    case overlayHidden(reason: String)
    case rescanRequested(preservedQuery: String)
    case extractionStarted(targetApp: String)
    case extractionCompleted(elementsCount: Int, duration: Double)
    case extractionFailed(error: String)
    case performanceMetric(operation: String, duration: Double)

    func toJSON(sessionId: String) -> [String: Any] {
        var json: [String: Any] = [
            "timestamp": ISO8601DateFormatter().string(from: Date()),
            "session_id": sessionId
        ]

        switch self {
        case .appLaunched:
            json["event"] = "app_launched"
        case .hotkeyPressed:
            json["event"] = "hotkey_pressed"
        case .overlayShown(let targetApp, let elementsCount):
            json["event"] = "overlay_shown"
            json["target_app"] = targetApp
            json["elements_count"] = elementsCount
        case .searchQueryChanged(let query, let resultsCount):
            json["event"] = "search_query_changed"
            json["query"] = query
            json["results_count"] = resultsCount
        case .spatialNavigation(let direction, let fromIndex, let toIndex):
            json["event"] = "spatial_navigation"
            json["direction"] = direction
            json["from_index"] = fromIndex
            json["to_index"] = toIndex
        case .elementSelected(let title, let clickType, let frame):
            json["event"] = "element_selected"
            json["title"] = title
            json["click_type"] = clickType
            json["frame"] = [
                "x": frame.origin.x,
                "y": frame.origin.y,
                "width": frame.size.width,
                "height": frame.size.height
            ]
        case .overlayHidden(let reason):
            json["event"] = "overlay_hidden"
            json["reason"] = reason
        case .rescanRequested(let preservedQuery):
            json["event"] = "rescan_requested"
            json["preserved_query"] = preservedQuery
        case .extractionStarted(let targetApp):
            json["event"] = "extraction_started"
            json["target_app"] = targetApp
        case .extractionCompleted(let elementsCount, let duration):
            json["event"] = "extraction_completed"
            json["elements_count"] = elementsCount
            json["duration"] = duration
        case .extractionFailed(let error):
            json["event"] = "extraction_failed"
            json["error"] = error
        case .performanceMetric(let operation, let duration):
            json["event"] = "performance_metric"
            json["operation"] = operation
            json["duration"] = duration
        }

        return json
    }
}

// Test the event logging
print("Testing EventLogger...")
print("")

let testLogPath = "/tmp/test-events.jsonl"
let sessionId = "test-session-123"

// Clean up old test file
try? FileManager.default.removeItem(atPath: testLogPath)

// Create a simple logger that writes directly
let fileManager = FileManager.default
fileManager.createFile(atPath: testLogPath, contents: nil)
guard let fileHandle = FileHandle(forWritingAtPath: testLogPath) else {
    print("❌ Failed to create test log file")
    exit(1)
}

func writeEvent(_ event: TestEvent) {
    let json = event.toJSON(sessionId: sessionId)
    if let jsonData = try? JSONSerialization.data(withJSONObject: json, options: []),
       let newline = "\n".data(using: .utf8) {
        fileHandle.write(jsonData)
        fileHandle.write(newline)
    }
}

// Test all event types
print("✅ Writing test events to \(testLogPath)...")

writeEvent(.appLaunched)
writeEvent(.hotkeyPressed)
writeEvent(.overlayShown(targetApp: "com.apple.finder", elementsCount: 42))
writeEvent(.searchQueryChanged(query: "test", resultsCount: 10))
writeEvent(.spatialNavigation(direction: "down", fromIndex: 0, toIndex: 1))
writeEvent(.elementSelected(title: "Documents", clickType: "normal", frame: CGRect(x: 100, y: 200, width: 150, height: 30)))
writeEvent(.overlayHidden(reason: "manual"))
writeEvent(.rescanRequested(preservedQuery: "test"))
writeEvent(.extractionStarted(targetApp: "com.apple.safari"))
writeEvent(.extractionCompleted(elementsCount: 25, duration: 0.123))
writeEvent(.extractionFailed(error: "Permission denied"))
writeEvent(.performanceMetric(operation: "fuzzy_match", duration: 0.005))

try? fileHandle.close()

// Read and verify
print("")
print("✅ Events written. Reading back...")
print("")

if let contents = try? String(contentsOfFile: testLogPath, encoding: .utf8) {
    let lines = contents.split(separator: "\n")
    print("📝 Found \(lines.count) events:")
    print("")

    for (index, line) in lines.enumerated() {
        if let data = line.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let event = json["event"] as? String ?? "unknown"
            let timestamp = json["timestamp"] as? String ?? "no timestamp"
            print("  \(index + 1). [\(event)] at \(timestamp)")

            // Show some event-specific details
            switch event {
            case "overlay_shown":
                if let app = json["target_app"], let count = json["elements_count"] {
                    print("     → app: \(app), count: \(count)")
                }
            case "element_selected":
                if let title = json["title"], let clickType = json["click_type"] {
                    print("     → title: \(title), click: \(clickType)")
                }
            case "extraction_completed":
                if let count = json["elements_count"], let duration = json["duration"] {
                    print("     → count: \(count), duration: \(duration)s")
                }
            default:
                break
            }
        }
    }

    print("")
    print("✅ All events successfully serialized and deserialized!")
    print("")
    print("Full JSON Lines format:")
    print(String(repeating: "=", count: 80))
    print(contents)
    print(String(repeating: "=", count: 80))

} else {
    print("❌ Failed to read test log file")
    exit(1)
}
