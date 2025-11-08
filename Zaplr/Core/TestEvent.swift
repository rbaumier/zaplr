import Foundation
import CoreGraphics

/// Thread-safe ISO8601 formatter
private class ThreadSafeISO8601Formatter {
    static let shared = ThreadSafeISO8601Formatter()

    private let formatter = ISO8601DateFormatter()
    private let lock = NSLock()

    private init() {}

    func string(from date: Date) -> String {
        lock.lock()
        let result = formatter.string(from: date)
        lock.unlock()
        return result
    }
}

/// Represents all types of events we want to log during testing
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

    /// Convert event to JSON dictionary
    func toJSON(sessionId: String) -> [String: Any] {
        var json: [String: Any] = [
            "timestamp": ThreadSafeISO8601Formatter.shared.string(from: Date()),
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
