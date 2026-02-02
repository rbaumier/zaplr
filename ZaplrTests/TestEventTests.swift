import XCTest
import CoreGraphics
@testable import Zaplr

final class TestEventTests: XCTestCase {

    private let sessionId = "test-session-123"

    // MARK: - Common JSON fields

    func testAllEventsContainTimestampAndSessionId() {
        let events: [TestEvent] = [
            .appLaunched,
            .hotkeyPressed,
            .overlayShown(targetApp: "Safari", elementsCount: 5),
            .searchQueryChanged(query: "btn", resultsCount: 3),
            .spatialNavigation(direction: "right", fromIndex: 0, toIndex: 1),
            .elementSelected(title: "OK", clickType: "single", frame: .zero),
            .overlayHidden(reason: "escape"),
            .rescanRequested(preservedQuery: "search"),
            .extractionStarted(targetApp: "Finder"),
            .extractionCompleted(elementsCount: 10, duration: 0.5),
            .extractionFailed(error: "timeout"),
            .performanceMetric(operation: "render", duration: 0.1),
        ]

        for event in events {
            let json = event.toJSON(sessionId: sessionId)
            XCTAssertNotNil(json["timestamp"] as? String, "Missing timestamp for \(json["event"] ?? "unknown")")
            XCTAssertEqual(json["session_id"] as? String, sessionId)
        }
    }

    // MARK: - Timestamp format (ISO8601)

    func testTimestampIsISO8601Format() {
        let json = TestEvent.appLaunched.toJSON(sessionId: sessionId)
        let timestamp = json["timestamp"] as? String
        XCTAssertNotNil(timestamp)

        let formatter = ISO8601DateFormatter()
        let parsed = formatter.date(from: timestamp!)
        XCTAssertNotNil(parsed, "Timestamp '\(timestamp!)' is not valid ISO8601")
    }

    // MARK: - appLaunched

    func testAppLaunchedEvent() {
        let json = TestEvent.appLaunched.toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "app_launched")
    }

    // MARK: - hotkeyPressed

    func testHotkeyPressedEvent() {
        let json = TestEvent.hotkeyPressed.toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "hotkey_pressed")
    }

    // MARK: - overlayShown

    func testOverlayShownEvent() {
        let json = TestEvent.overlayShown(targetApp: "Safari", elementsCount: 42).toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "overlay_shown")
        XCTAssertEqual(json["target_app"] as? String, "Safari")
        XCTAssertEqual(json["elements_count"] as? Int, 42)
    }

    // MARK: - searchQueryChanged

    func testSearchQueryChangedEvent() {
        let json = TestEvent.searchQueryChanged(query: "button", resultsCount: 7).toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "search_query_changed")
        XCTAssertEqual(json["query"] as? String, "button")
        XCTAssertEqual(json["results_count"] as? Int, 7)
    }

    // MARK: - spatialNavigation

    func testSpatialNavigationEvent() {
        let json = TestEvent.spatialNavigation(direction: "down", fromIndex: 2, toIndex: 5).toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "spatial_navigation")
        XCTAssertEqual(json["direction"] as? String, "down")
        XCTAssertEqual(json["from_index"] as? Int, 2)
        XCTAssertEqual(json["to_index"] as? Int, 5)
    }

    // MARK: - elementSelected

    func testElementSelectedEvent() {
        let frame = CGRect(x: 10, y: 20, width: 100, height: 50)
        let json = TestEvent.elementSelected(title: "Submit", clickType: "double", frame: frame).toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "element_selected")
        XCTAssertEqual(json["title"] as? String, "Submit")
        XCTAssertEqual(json["click_type"] as? String, "double")

        let frameDict = json["frame"] as? [String: CGFloat]
        XCTAssertNotNil(frameDict)
        XCTAssertEqual(frameDict?["x"], 10)
        XCTAssertEqual(frameDict?["y"], 20)
        XCTAssertEqual(frameDict?["width"], 100)
        XCTAssertEqual(frameDict?["height"], 50)
    }

    // MARK: - overlayHidden

    func testOverlayHiddenEvent() {
        let json = TestEvent.overlayHidden(reason: "click_outside").toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "overlay_hidden")
        XCTAssertEqual(json["reason"] as? String, "click_outside")
    }

    // MARK: - rescanRequested

    func testRescanRequestedEvent() {
        let json = TestEvent.rescanRequested(preservedQuery: "search term").toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "rescan_requested")
        XCTAssertEqual(json["preserved_query"] as? String, "search term")
    }

    // MARK: - extractionStarted

    func testExtractionStartedEvent() {
        let json = TestEvent.extractionStarted(targetApp: "Xcode").toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "extraction_started")
        XCTAssertEqual(json["target_app"] as? String, "Xcode")
    }

    // MARK: - extractionCompleted

    func testExtractionCompletedEvent() {
        let json = TestEvent.extractionCompleted(elementsCount: 150, duration: 1.23).toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "extraction_completed")
        XCTAssertEqual(json["elements_count"] as? Int, 150)
        XCTAssertEqual(json["duration"] as? Double, 1.23)
    }

    // MARK: - extractionFailed

    func testExtractionFailedEvent() {
        let json = TestEvent.extractionFailed(error: "permission denied").toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "extraction_failed")
        XCTAssertEqual(json["error"] as? String, "permission denied")
    }

    // MARK: - performanceMetric

    func testPerformanceMetricEvent() {
        let json = TestEvent.performanceMetric(operation: "label_gen", duration: 0.045).toJSON(sessionId: sessionId)
        XCTAssertEqual(json["event"] as? String, "performance_metric")
        XCTAssertEqual(json["operation"] as? String, "label_gen")
        XCTAssertEqual(json["duration"] as? Double, 0.045)
    }
}
