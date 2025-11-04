import XCTest
@testable import Zaplr

/// Unit tests for error recovery strategies and retry logic
final class ErrorRecoveryTests: XCTestCase {

    // MARK: - AccessibilityError Tests

    func testAccessibilityErrorLocalizedDescription() {
        let permissionError = AccessibilityError.permissionDenied
        XCTAssertTrue(permissionError.localizedDescription.contains("permission"))

        let timeoutError = AccessibilityError.extractionTimeout
        XCTAssertTrue(timeoutError.localizedDescription.contains("timeout"))

        let invalidError = AccessibilityError.invalidElement(reason: "Test reason")
        XCTAssertTrue(invalidError.localizedDescription.contains("Test reason"))
    }

    func testAccessibilityErrorRecoverySuggestion() {
        let permissionError = AccessibilityError.permissionDenied
        let suggestion = permissionError.recoverySuggestion
        XCTAssertNotNil(suggestion)
        XCTAssertTrue(suggestion!.contains("System Preferences"))

        let cacheExpiredError = AccessibilityError.cacheExpired
        XCTAssertNil(cacheExpiredError.recoverySuggestion) // Automatic recovery
    }

    func testAccessibilityErrorIsRecoverable() {
        // Recoverable errors
        XCTAssertTrue(AccessibilityError.noFocusedApp.isRecoverable)
        XCTAssertTrue(AccessibilityError.extractionTimeout.isRecoverable)
        XCTAssertTrue(AccessibilityError.cacheExpired.isRecoverable)
        XCTAssertTrue(AccessibilityError.invalidElement(reason: "test").isRecoverable)

        // Non-recoverable errors
        XCTAssertFalse(AccessibilityError.permissionDenied.isRecoverable)
        XCTAssertFalse(AccessibilityError.systemError(underlying: NSError(domain: "test", code: 1)).isRecoverable)
    }

    func testAccessibilityErrorSeverity() {
        // Critical severity
        XCTAssertEqual(AccessibilityError.permissionDenied.severity, .critical)
        XCTAssertEqual(AccessibilityError.systemError(underlying: NSError(domain: "test", code: 1)).severity, .critical)

        // High severity
        XCTAssertEqual(AccessibilityError.targetAppTerminated(bundleID: "test").severity, .high)
        XCTAssertEqual(AccessibilityError.memoryPressure(availableMemory: 100).severity, .high)

        // Medium severity
        XCTAssertEqual(AccessibilityError.noFocusedApp.severity, .medium)
        XCTAssertEqual(AccessibilityError.extractionTimeout.severity, .medium)

        // Low severity
        XCTAssertEqual(AccessibilityError.invalidElement(reason: "test").severity, .low)
        XCTAssertEqual(AccessibilityError.cacheExpired.severity, .low)
    }

    func testAccessibilityErrorEquality() {
        // Simple cases
        XCTAssertEqual(AccessibilityError.permissionDenied, AccessibilityError.permissionDenied)
        XCTAssertEqual(AccessibilityError.noFocusedApp, AccessibilityError.noFocusedApp)
        XCTAssertNotEqual(AccessibilityError.permissionDenied, AccessibilityError.noFocusedApp)

        // With associated values
        XCTAssertEqual(
            AccessibilityError.invalidElement(reason: "test"),
            AccessibilityError.invalidElement(reason: "test")
        )
        XCTAssertNotEqual(
            AccessibilityError.invalidElement(reason: "test1"),
            AccessibilityError.invalidElement(reason: "test2")
        )

        // System errors always unequal (can't compare underlying errors)
        let error1 = AccessibilityError.systemError(underlying: NSError(domain: "test", code: 1))
        let error2 = AccessibilityError.systemError(underlying: NSError(domain: "test", code: 1))
        XCTAssertNotEqual(error1, error2)
    }

    // MARK: - ErrorSeverity Tests

    func testErrorSeverityOrdering() {
        XCTAssertLessThan(ErrorSeverity.low, ErrorSeverity.medium)
        XCTAssertLessThan(ErrorSeverity.medium, ErrorSeverity.high)
        XCTAssertLessThan(ErrorSeverity.high, ErrorSeverity.critical)
    }

    // MARK: - RetryConfig Tests

    func testRetryConfigDefaultSettings() {
        let config = RetryConfig.default

        XCTAssertEqual(config.maxAttempts, 3)
        XCTAssertEqual(config.initialDelay, 0.1)
        XCTAssertEqual(config.backoffMultiplier, 2.0)

        // Should retry recoverable errors
        XCTAssertTrue(config.shouldRetry(.noFocusedApp))
        XCTAssertTrue(config.shouldRetry(.extractionTimeout))

        // Should not retry non-recoverable errors
        XCTAssertFalse(config.shouldRetry(.permissionDenied))
    }

    func testRetryConfigAggressive() {
        let config = RetryConfig.aggressive

        XCTAssertEqual(config.maxAttempts, 5)
        XCTAssertEqual(config.initialDelay, 0.05)
        XCTAssertEqual(config.backoffMultiplier, 1.5)

        // Should retry all recoverable errors
        XCTAssertTrue(config.shouldRetry(.cacheExpired))
    }

    func testRetryConfigConservative() {
        let config = RetryConfig.conservative

        XCTAssertEqual(config.maxAttempts, 2)
        XCTAssertEqual(config.initialDelay, 0.25)
        XCTAssertEqual(config.backoffMultiplier, 3.0)

        // Should not retry critical errors even if recoverable
        let criticalError = AccessibilityError.permissionDenied
        XCTAssertFalse(config.shouldRetry(criticalError))

        // Should retry non-critical recoverable errors
        XCTAssertTrue(config.shouldRetry(.noFocusedApp))
    }

    // MARK: - ExtractionProgressEvent Tests

    func testExtractionProgressEventTypes() {
        // Test that all event types can be created
        let _ = ExtractionProgressEvent.extractionStarted(targetApp: "Safari")
        let _ = ExtractionProgressEvent.extractionCompleted(elementCount: 10, duration: 1.5)
        let _ = ExtractionProgressEvent.filteringCompleted(originalCount: 20, filteredCount: 10)
        let _ = ExtractionProgressEvent.extractionFailed(error: .noFocusedApp)
        let _ = ExtractionProgressEvent.extractionRetrying(attempt: 1, error: .extractionTimeout, delay: 0.1)
    }

    // MARK: - Observer Pattern Tests

    func testExtractionCoordinatorObserverRegistration() {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        let observer = MockProgressObserver()
        coordinator.addObserver(observer)

        // Observer should be registered
        // Note: We can't directly test this without exposing internal state
        // In a real scenario, we'd trigger an extraction and verify events were received
    }

    func testExtractionCoordinatorObserverRemoval() {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        let observer = MockProgressObserver()
        coordinator.addObserver(observer)
        coordinator.removeObserver(observer)

        // Observer should be removed
        // Again, verification would require triggering events
    }

    // MARK: - Integration Tests

    func testRetryLogicWithRecoverableError() async {
        // This would require mocking the extraction process
        // For now, we'll test the retry config logic separately

        let config = RetryConfig(
            maxAttempts: 3,
            initialDelay: 0.01, // Very short for testing
            backoffMultiplier: 2.0,
            shouldRetry: { $0.isRecoverable }
        )

        var attemptCount = 0
        var delays: [TimeInterval] = []

        // Simulate retry logic
        var delay = config.initialDelay
        while attemptCount < config.maxAttempts {
            attemptCount += 1
            if attemptCount > 1 {
                delays.append(delay)
                delay *= config.backoffMultiplier
            }
        }

        XCTAssertEqual(attemptCount, 3)
        XCTAssertEqual(delays.count, 2) // First attempt has no delay
        XCTAssertEqual(delays[0], 0.01, accuracy: 0.001)
        XCTAssertEqual(delays[1], 0.02, accuracy: 0.001)
    }
}

// MARK: - Mock Observer for Testing

class MockProgressObserver: ExtractionProgressObserver {
    var events: [ExtractionProgressEvent] = []

    func extractionProgress(_ event: ExtractionProgressEvent) {
        events.append(event)
    }

    func clearEvents() {
        events.removeAll()
    }

    func hasEvent(_ matcher: (ExtractionProgressEvent) -> Bool) -> Bool {
        return events.contains(where: matcher)
    }
}
