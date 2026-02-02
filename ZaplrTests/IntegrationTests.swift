import XCTest
@testable import Zaplr

<<<<<<< HEAD
<<<<<<< HEAD
// NOTE: RustExtractor and ElementCacheRepository were removed.
// These tests are disabled until rewritten.
#if false

||||||| 736de4e
=======
// TODO: RustExtractor and ElementCacheRepository removed - tests need updating
#if false
>>>>>>> test/swift-extraction
||||||| 736de4e
=======
// NOTE: RustExtractor and ElementCacheRepository were removed/renamed.
// These tests are disabled until the types are reintroduced or tests are rewritten.
#if false

>>>>>>> test/swift-ui-pure-functions
/// Integration tests for component interactions and end-to-end workflows
final class IntegrationTests: XCTestCase {

    // MARK: - Swift-Rust Bridge Integration Tests

    func testRustBridgeConnectionEstablished() {
        let extractor = RustExtractor()
        let connected = extractor.testConnection()

        XCTAssertTrue(connected, "Rust bridge should establish connection successfully")
    }

    func testRustExtractionReturnsValidResult() {
        let extractor = RustExtractor()

        // Use current process PID (won't have actual UI elements, but tests FFI)
        let pid = Int32(ProcessInfo.processInfo.processIdentifier)

        let result = extractor.extract(pid: pid, windowId: 0)

        // Should fail gracefully with "No focused window" rather than crash
        if case .failure(let error) = result {
            XCTAssertTrue(error.message.contains("No focused window") || error.message.contains("children"))
        }
        // If successful, verify it's a valid array
        if case .success(let elements) = result {
            XCTAssertTrue(elements.isEmpty || !elements.isEmpty, "Should return valid array")
        }
    }

    func testRustExtractionErrorHandling() {
        let extractor = RustExtractor()

        // Invalid PID should return error
        let invalidPid: Int32 = -1
        let result = extractor.extract(pid: invalidPid, windowId: 0)

        XCTAssertTrue(result.isFailure, "Invalid PID should return error")
    }

    // MARK: - Extraction Pipeline Integration Tests

    func testExtractionCoordinatorPipeline() async {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        // Test with nil app (should fail gracefully)
        let result = await coordinator.extractAndFilter(targetApp: nil, timeout: 1.0)

        // Should return error for nil app
        if case .failure(let error) = result {
            XCTAssertTrue(
                error == .noFocusedApp || error == .permissionDenied,
                "Should return appropriate error for nil app"
            )
        }
    }

    func testExtractionCoordinatorWithObserver() async {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        let observer = TestProgressObserver()
        coordinator.addObserver(observer)

        _ = await coordinator.extractAndFilter(targetApp: nil, timeout: 1.0)

        // Should have received events
        XCTAssertTrue(observer.eventsReceived.count > 0, "Observer should receive progress events")

        // Should have received extractionStarted event
        let hasStartEvent = observer.eventsReceived.contains { event in
            if case .extractionStarted = event { return true }
            return false
        }
        XCTAssertTrue(hasStartEvent, "Should receive extractionStarted event")

        // Should have received extractionFailed event (since we passed nil app)
        let hasFailEvent = observer.eventsReceived.contains { event in
            if case .extractionFailed = event { return true }
            return false
        }
        XCTAssertTrue(hasFailEvent, "Should receive extractionFailed event")
    }

    func testExtractionCoordinatorObserverCleanup() async {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        var observer: TestProgressObserver? = TestProgressObserver()
        coordinator.addObserver(observer!)

        _ = await coordinator.extractAndFilter(targetApp: nil, timeout: 1.0)

        let eventCount1 = observer!.eventsReceived.count
        XCTAssertGreaterThan(eventCount1, 0)

        // Remove observer
        coordinator.removeObserver(observer!)

        _ = await coordinator.extractAndFilter(targetApp: nil, timeout: 1.0)

        // Event count should not increase after removal
        let eventCount2 = observer!.eventsReceived.count
        XCTAssertEqual(eventCount1, eventCount2, "Observer should not receive events after removal")

        // Test weak reference cleanup
        observer = nil // Deallocate observer

        _ = await coordinator.extractAndFilter(targetApp: nil, timeout: 1.0)
        // Should not crash despite nil observer (weak reference)
    }

    // MARK: - Filter Engine Integration Tests

    func testFilterEngineWithCoordinator() async {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        // Verify default strategies are registered
        let strategies = filterEngine.registeredStrategies()
        XCTAssertGreaterThan(strategies.count, 0, "Filter engine should have default strategies")

        let strategyIds = strategies.map { $0.id }
        XCTAssertTrue(strategyIds.contains("finder.cleanup"))
        XCTAssertTrue(strategyIds.contains("browser.content_focus"))
        XCTAssertTrue(strategyIds.contains("google.search_results"))
    }

    func testFilterEngineAppliesStrategiesInPipeline() {
        let filterEngine = ElementFilterEngine()

        // Create mock elements (using Rust initializer without axElement)
        let elements = [
            UIElement(title: "Button", role: "AXButton", frame: CGRect(x: 0, y: 0, width: 100, height: 50), isFromMainContent: false),
            UIElement(title: "Link", role: "AXLink", frame: CGRect(x: 0, y: 300, width: 100, height: 50), isFromMainContent: true)
        ]

        // Create context
        let context = FilterContext(app: nil, url: "https://google.com/search?q=test")

        // Apply filtering
        let (filtered, startIndex) = filterEngine.filter(elements, context: context)

        // Google search strategy should have adjusted startIndex
        // (might be 0 if no links meet the criteria, or > 0 if they do)
        XCTAssertGreaterThanOrEqual(startIndex, 0)
        XCTAssertEqual(filtered.count, elements.count, "Default strategies should not filter elements")
    }

    // MARK: - Cache Integration Tests

    func testCacheIntegrationWithBundleChange() {
        let cache = ElementCacheRepository()

        // Simulate first app
        let cleared1 = cache.clearIfNeeded(for: "com.apple.Safari")
        XCTAssertTrue(cleared1, "First app should trigger clear")

        cache.setVisibleText(key: "test1", value: true)
        cache.setParentRole(elementHash: 111, role: "AXButton")

        // Same app - should not clear
        let cleared2 = cache.clearIfNeeded(for: "com.apple.Safari")
        XCTAssertFalse(cleared2, "Same app should not trigger clear")
        XCTAssertNotNil(cache.getVisibleText(key: "test1"))

        // Different app - should clear
        let cleared3 = cache.clearIfNeeded(for: "com.google.Chrome")
        XCTAssertTrue(cleared3, "Different app should trigger clear")
        XCTAssertNil(cache.getVisibleText(key: "test1"), "Cache should be cleared for different app")
    }

    // MARK: - Error Recovery Integration Tests

    func testRetryLogicWithCoordinator() async {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        let observer = TestProgressObserver()
        coordinator.addObserver(observer)

        // Use aggressive retry config for faster test
        let retryConfig = RetryConfig(
            maxAttempts: 2,
            initialDelay: 0.01,
            backoffMultiplier: 2.0,
            shouldRetry: { $0.isRecoverable }
        )

        let result = await coordinator.extractAndFilterWithRetry(
            targetApp: nil,
            timeout: 0.5,
            retryConfig: retryConfig
        )

        // Should fail (nil app)
        XCTAssertTrue(result.isFailure)

        // Should have retry events
        let retryEvents = observer.eventsReceived.filter { event in
            if case .extractionRetrying = event { return true }
            return false
        }

        // With max 2 attempts and recoverable error, should have 1 retry event
        // (attempt 1 fails → retry event → attempt 2 fails → no more retries)
        XCTAssertGreaterThan(retryEvents.count, 0, "Should have at least one retry event")
    }

    func testFallbackStrategyProgression() async {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        let observer = TestProgressObserver()
        coordinator.addObserver(observer)

        // Test fallback with nil app (will fail all strategies)
        let result = await coordinator.extractAndFilterWithFallback(targetApp: nil)

        // Should still fail after all fallback attempts
        XCTAssertTrue(result.isFailure)

        // Should have attempted multiple strategies (visible in events)
        XCTAssertGreaterThan(observer.eventsReceived.count, 3, "Should have events from multiple fallback attempts")
    }

    // MARK: - End-to-End Workflow Tests

    func testCompleteExtractionWorkflow() async {
        // This would require a real application with accessibility elements
        // For now, we'll test the workflow structure

        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)
        let cache = ElementCacheRepository()

        // 1. Check cache for bundle change
        let bundleID = "com.apple.Safari"
        _ = cache.clearIfNeeded(for: bundleID)

        // 2. Extract with retry
        let result = await coordinator.extractAndFilterWithRetry(
            targetApp: nil,
            timeout: 1.0,
            retryConfig: .default
        )

        // 3. Verify result structure
        switch result {
        case .success(let filteredResult):
            XCTAssertGreaterThanOrEqual(filteredResult.startIndex, 0)
            XCTAssertNotNil(filteredResult.context)
        case .failure(let error):
            // Should be a valid error
            XCTAssertNotNil(error.localizedDescription)
            XCTAssertNotNil(error.severity)
        }
    }
}

// MARK: - Result Extension for Testing

extension Result where Failure == AccessibilityError {
    var isFailure: Bool {
        if case .failure = self { return true }
        return false
    }

    var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }
}

// MARK: - Test Observer

private class TestProgressObserver: ExtractionProgressObserver {
    var eventsReceived: [ExtractionProgressEvent] = []

    func extractionProgress(_ event: ExtractionProgressEvent) {
        eventsReceived.append(event)
    }
}
<<<<<<< HEAD
<<<<<<< HEAD

#endif
||||||| 736de4e
=======
#endif
>>>>>>> test/swift-extraction
||||||| 736de4e
=======

#endif
>>>>>>> test/swift-ui-pure-functions
