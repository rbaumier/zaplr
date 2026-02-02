import XCTest
@testable import Zaplr

// MARK: - AccessibilityError Tests

final class AccessibilityErrorTests: XCTestCase {

    // MARK: - localizedDescription

    func testPermissionDeniedDescription() {
        let error = AccessibilityError.permissionDenied
        XCTAssertTrue(error.localizedDescription.contains("permission denied"))
    }

    func testNoFocusedAppDescription() {
        let error = AccessibilityError.noFocusedApp
        XCTAssertTrue(error.localizedDescription.contains("No focused application"))
    }

    func testExtractionTimeoutDescription() {
        let error = AccessibilityError.extractionTimeout
        XCTAssertTrue(error.localizedDescription.contains("timed out"))
    }

    func testInvalidElementDescription() {
        let error = AccessibilityError.invalidElement(reason: "missing role")
        XCTAssertTrue(error.localizedDescription.contains("missing role"))
    }

    func testAttributeAccessFailedDescription() {
        let error = AccessibilityError.attributeAccessFailed(attribute: "AXTitle", element: "button")
        XCTAssertTrue(error.localizedDescription.contains("AXTitle"))
        XCTAssertTrue(error.localizedDescription.contains("button"))
    }

    func testSystemErrorDescription() {
        let underlying = NSError(domain: "test", code: 42, userInfo: [NSLocalizedDescriptionKey: "boom"])
        let error = AccessibilityError.systemError(underlying: underlying)
        XCTAssertTrue(error.localizedDescription.contains("System error"))
    }

    func testMemoryPressureDescription() {
        let error = AccessibilityError.memoryPressure(availableMemory: 500_000_000)
        XCTAssertTrue(error.localizedDescription.contains("500MB"))
    }

    func testTargetAppNotRunningDescription() {
        let error = AccessibilityError.targetAppNotRunning(bundleID: "com.example.app")
        XCTAssertTrue(error.localizedDescription.contains("com.example.app"))
    }

    func testTargetAppTerminatedDescription() {
        let error = AccessibilityError.targetAppTerminated(bundleID: "com.example.app")
        XCTAssertTrue(error.localizedDescription.contains("com.example.app"))
    }

    func testCacheExpiredDescription() {
        let error = AccessibilityError.cacheExpired
        XCTAssertTrue(error.localizedDescription.contains("expired"))
    }

    func testCacheCorruptedDescription() {
        let error = AccessibilityError.cacheCorrupted
        XCTAssertTrue(error.localizedDescription.contains("corrupted"))
    }

    // MARK: - recoverySuggestion

    func testPermissionDeniedRecovery() {
        XCTAssertNotNil(AccessibilityError.permissionDenied.recoverySuggestion)
        XCTAssertTrue(AccessibilityError.permissionDenied.recoverySuggestion!.contains("System Preferences"))
    }

    func testNoFocusedAppRecovery() {
        XCTAssertNotNil(AccessibilityError.noFocusedApp.recoverySuggestion)
    }

    func testExtractionTimeoutRecovery() {
        XCTAssertNotNil(AccessibilityError.extractionTimeout.recoverySuggestion)
    }

    func testInvalidElementRecovery() {
        XCTAssertNotNil(AccessibilityError.invalidElement(reason: "test").recoverySuggestion)
    }

    func testAttributeAccessFailedRecovery() {
        XCTAssertNotNil(AccessibilityError.attributeAccessFailed(attribute: "a", element: "b").recoverySuggestion)
    }

    func testSystemErrorRecovery() {
        let err = AccessibilityError.systemError(underlying: NSError(domain: "", code: 0))
        XCTAssertNotNil(err.recoverySuggestion)
    }

    func testMemoryPressureRecovery() {
        XCTAssertNotNil(AccessibilityError.memoryPressure(availableMemory: 0).recoverySuggestion)
    }

    func testTargetAppNotRunningRecovery() {
        XCTAssertNotNil(AccessibilityError.targetAppNotRunning(bundleID: "x").recoverySuggestion)
    }

    func testTargetAppTerminatedRecovery() {
        XCTAssertNotNil(AccessibilityError.targetAppTerminated(bundleID: "x").recoverySuggestion)
    }

    func testCacheExpiredRecoveryIsNil() {
        XCTAssertNil(AccessibilityError.cacheExpired.recoverySuggestion)
    }

    func testCacheCorruptedRecoveryIsNil() {
        XCTAssertNil(AccessibilityError.cacheCorrupted.recoverySuggestion)
    }

    // MARK: - isRecoverable

    func testPermissionDeniedIsNotRecoverable() {
        XCTAssertFalse(AccessibilityError.permissionDenied.isRecoverable)
    }

    func testSystemErrorIsNotRecoverable() {
        let err = AccessibilityError.systemError(underlying: NSError(domain: "", code: 0))
        XCTAssertFalse(err.isRecoverable)
    }

    func testRecoverableErrors() {
        let recoverables: [AccessibilityError] = [
            .noFocusedApp,
            .extractionTimeout,
            .invalidElement(reason: "test"),
            .attributeAccessFailed(attribute: "a", element: "b"),
            .memoryPressure(availableMemory: 0),
            .targetAppNotRunning(bundleID: "x"),
            .targetAppTerminated(bundleID: "x"),
            .cacheExpired,
            .cacheCorrupted,
        ]
        for error in recoverables {
            XCTAssertTrue(error.isRecoverable, "\(error) should be recoverable")
        }
    }

    // MARK: - severity

    func testPermissionDeniedSeverity() {
        XCTAssertEqual(AccessibilityError.permissionDenied.severity, .critical)
    }

    func testSystemErrorSeverity() {
        let err = AccessibilityError.systemError(underlying: NSError(domain: "", code: 0))
        XCTAssertEqual(err.severity, .critical)
    }

    func testTargetAppTerminatedSeverity() {
        XCTAssertEqual(AccessibilityError.targetAppTerminated(bundleID: "x").severity, .high)
    }

    func testMemoryPressureSeverity() {
        XCTAssertEqual(AccessibilityError.memoryPressure(availableMemory: 0).severity, .high)
    }

    func testNoFocusedAppSeverity() {
        XCTAssertEqual(AccessibilityError.noFocusedApp.severity, .medium)
    }

    func testExtractionTimeoutSeverity() {
        XCTAssertEqual(AccessibilityError.extractionTimeout.severity, .medium)
    }

    func testTargetAppNotRunningSeverity() {
        XCTAssertEqual(AccessibilityError.targetAppNotRunning(bundleID: "x").severity, .medium)
    }

    func testInvalidElementSeverity() {
        XCTAssertEqual(AccessibilityError.invalidElement(reason: "r").severity, .low)
    }

    func testAttributeAccessFailedSeverity() {
        XCTAssertEqual(AccessibilityError.attributeAccessFailed(attribute: "a", element: "e").severity, .low)
    }

    func testCacheExpiredSeverity() {
        XCTAssertEqual(AccessibilityError.cacheExpired.severity, .low)
    }

    func testCacheCorruptedSeverity() {
        XCTAssertEqual(AccessibilityError.cacheCorrupted.severity, .low)
    }

    // MARK: - Equatable

    func testSimpleCasesEquality() {
        XCTAssertEqual(AccessibilityError.permissionDenied, .permissionDenied)
        XCTAssertEqual(AccessibilityError.noFocusedApp, .noFocusedApp)
        XCTAssertEqual(AccessibilityError.extractionTimeout, .extractionTimeout)
        XCTAssertEqual(AccessibilityError.cacheExpired, .cacheExpired)
        XCTAssertEqual(AccessibilityError.cacheCorrupted, .cacheCorrupted)
    }

    func testInvalidElementEquality() {
        XCTAssertEqual(
            AccessibilityError.invalidElement(reason: "a"),
            AccessibilityError.invalidElement(reason: "a")
        )
        XCTAssertNotEqual(
            AccessibilityError.invalidElement(reason: "a"),
            AccessibilityError.invalidElement(reason: "b")
        )
    }

    func testAttributeAccessFailedEquality() {
        XCTAssertEqual(
            AccessibilityError.attributeAccessFailed(attribute: "x", element: "y"),
            AccessibilityError.attributeAccessFailed(attribute: "x", element: "y")
        )
        XCTAssertNotEqual(
            AccessibilityError.attributeAccessFailed(attribute: "x", element: "y"),
            AccessibilityError.attributeAccessFailed(attribute: "x", element: "z")
        )
    }

    func testMemoryPressureEquality() {
        XCTAssertEqual(
            AccessibilityError.memoryPressure(availableMemory: 100),
            AccessibilityError.memoryPressure(availableMemory: 100)
        )
        XCTAssertNotEqual(
            AccessibilityError.memoryPressure(availableMemory: 100),
            AccessibilityError.memoryPressure(availableMemory: 200)
        )
    }

    func testTargetAppNotRunningEquality() {
        XCTAssertEqual(
            AccessibilityError.targetAppNotRunning(bundleID: "a"),
            AccessibilityError.targetAppNotRunning(bundleID: "a")
        )
        XCTAssertNotEqual(
            AccessibilityError.targetAppNotRunning(bundleID: "a"),
            AccessibilityError.targetAppNotRunning(bundleID: "b")
        )
    }

    func testTargetAppTerminatedEquality() {
        XCTAssertEqual(
            AccessibilityError.targetAppTerminated(bundleID: "a"),
            AccessibilityError.targetAppTerminated(bundleID: "a")
        )
        XCTAssertNotEqual(
            AccessibilityError.targetAppTerminated(bundleID: "a"),
            AccessibilityError.targetAppTerminated(bundleID: "b")
        )
    }

    func testSystemErrorsAreNeverEqual() {
        let e1 = AccessibilityError.systemError(underlying: NSError(domain: "x", code: 1))
        let e2 = AccessibilityError.systemError(underlying: NSError(domain: "x", code: 1))
        XCTAssertNotEqual(e1, e2, "systemError uses conservative inequality")
    }

    func testDifferentCasesAreNotEqual() {
        XCTAssertNotEqual(AccessibilityError.permissionDenied, .noFocusedApp)
        XCTAssertNotEqual(AccessibilityError.cacheExpired, .cacheCorrupted)
        XCTAssertNotEqual(
            AccessibilityError.targetAppNotRunning(bundleID: "a"),
            AccessibilityError.targetAppTerminated(bundleID: "a")
        )
    }
}

// MARK: - ErrorSeverity Tests

final class ErrorSeverityTests: XCTestCase {

    func testComparableOrdering() {
        XCTAssertTrue(ErrorSeverity.low < .medium)
        XCTAssertTrue(ErrorSeverity.medium < .high)
        XCTAssertTrue(ErrorSeverity.high < .critical)
    }

    func testLowIsLessThanCritical() {
        XCTAssertTrue(ErrorSeverity.low < .critical)
    }

    func testEqualSeveritiesAreNotLessThan() {
        XCTAssertFalse(ErrorSeverity.medium < .medium)
    }

    func testRawValues() {
        XCTAssertEqual(ErrorSeverity.low.rawValue, 0)
        XCTAssertEqual(ErrorSeverity.medium.rawValue, 1)
        XCTAssertEqual(ErrorSeverity.high.rawValue, 2)
        XCTAssertEqual(ErrorSeverity.critical.rawValue, 3)
    }

    func testSortingArray() {
        let unsorted: [ErrorSeverity] = [.critical, .low, .high, .medium]
        let sorted = unsorted.sorted()
        XCTAssertEqual(sorted, [.low, .medium, .high, .critical])
    }
}

// MARK: - RetryConfig Tests

final class RetryConfigTests: XCTestCase {

    func testDefaultConfig() {
        let config = RetryConfig.default
        XCTAssertEqual(config.maxAttempts, 3)
        XCTAssertEqual(config.initialDelay, 0.1, accuracy: 0.001)
        XCTAssertEqual(config.backoffMultiplier, 2.0, accuracy: 0.001)
    }

    func testDefaultShouldRetryRecoverable() {
        let config = RetryConfig.default
        XCTAssertTrue(config.shouldRetry(.noFocusedApp))
        XCTAssertTrue(config.shouldRetry(.extractionTimeout))
        XCTAssertTrue(config.shouldRetry(.cacheExpired))
    }

    func testDefaultShouldNotRetryNonRecoverable() {
        let config = RetryConfig.default
        XCTAssertFalse(config.shouldRetry(.permissionDenied))
        XCTAssertFalse(config.shouldRetry(.systemError(underlying: NSError(domain: "", code: 0))))
    }

    func testAggressiveConfig() {
        let config = RetryConfig.aggressive
        XCTAssertEqual(config.maxAttempts, 5)
        XCTAssertEqual(config.initialDelay, 0.05, accuracy: 0.001)
        XCTAssertEqual(config.backoffMultiplier, 1.5, accuracy: 0.001)
    }

    func testAggressiveShouldRetryRecoverable() {
        let config = RetryConfig.aggressive
        XCTAssertTrue(config.shouldRetry(.extractionTimeout))
        XCTAssertFalse(config.shouldRetry(.permissionDenied))
    }

    func testConservativeConfig() {
        let config = RetryConfig.conservative
        XCTAssertEqual(config.maxAttempts, 2)
        XCTAssertEqual(config.initialDelay, 0.25, accuracy: 0.001)
        XCTAssertEqual(config.backoffMultiplier, 3.0, accuracy: 0.001)
    }

    func testConservativeShouldNotRetryCritical() {
        let config = RetryConfig.conservative
        // permissionDenied is critical AND non-recoverable
        XCTAssertFalse(config.shouldRetry(.permissionDenied))
        // systemError is critical AND non-recoverable
        XCTAssertFalse(config.shouldRetry(.systemError(underlying: NSError(domain: "", code: 0))))
    }

    func testConservativeRetriesRecoverableNonCritical() {
        let config = RetryConfig.conservative
        XCTAssertTrue(config.shouldRetry(.noFocusedApp))
        XCTAssertTrue(config.shouldRetry(.cacheExpired))
    }
}

// MARK: - ElementDeduplicator Tests

final class ElementDeduplicatorTests: XCTestCase {

    var deduplicator: ElementDeduplicator!

    override func setUp() {
        super.setUp()
        deduplicator = ElementDeduplicator()
    }

    override func tearDown() {
        deduplicator = nil
        super.tearDown()
    }

    private func makeElement(title: String, role: String, frame: CGRect) -> UIElement {
        return UIElement(
            title: title,
            role: role,
            frame: frame,
            isFromMainContent: false
        )
    }

    func testEmptyArray() {
        let result = deduplicator.deduplicate([])
        XCTAssertTrue(result.isEmpty)
    }

    func testSingleElement() {
        let element = makeElement(title: "OK", role: "AXButton", frame: CGRect(x: 0, y: 0, width: 100, height: 30))
        let result = deduplicator.deduplicate([element])
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].title, "OK")
    }

    func testIdenticalElementsDeduped() {
        let frame = CGRect(x: 10, y: 20, width: 100, height: 30)
        let e1 = makeElement(title: "Submit", role: "AXButton", frame: frame)
        let e2 = makeElement(title: "Submit", role: "AXButton", frame: frame)
        let result = deduplicator.deduplicate([e1, e2])
        XCTAssertEqual(result.count, 1)
    }

    func testDifferentRolesNotDeduped() {
        let frame = CGRect(x: 10, y: 20, width: 100, height: 30)
        let button = makeElement(title: "Submit", role: "AXButton", frame: frame)
        let link = makeElement(title: "Submit", role: "AXLink", frame: frame)
        let result = deduplicator.deduplicate([button, link])
        XCTAssertEqual(result.count, 2)
    }

    func testDifferentFramesNotDeduped() {
        let e1 = makeElement(title: "OK", role: "AXButton", frame: CGRect(x: 0, y: 0, width: 100, height: 30))
        let e2 = makeElement(title: "OK", role: "AXButton", frame: CGRect(x: 200, y: 0, width: 100, height: 30))
        let result = deduplicator.deduplicate([e1, e2])
        XCTAssertEqual(result.count, 2)
    }

    func testOverlappingFramesWithSameTitleStillDedupedIfRounded() {
        // Frames differ by <0.05 which rounds to same value at 1 decimal
        let e1 = makeElement(title: "X", role: "AXButton", frame: CGRect(x: 10.02, y: 20.03, width: 100.01, height: 30.04))
        let e2 = makeElement(title: "X", role: "AXButton", frame: CGRect(x: 10.04, y: 20.01, width: 100.03, height: 30.02))
        let result = deduplicator.deduplicate([e1, e2])
        XCTAssertEqual(result.count, 1, "Frames that round to same values should be deduped")
    }

    func testMultipleDuplicatesOnlyKeepFirst() {
        let frame = CGRect(x: 0, y: 0, width: 50, height: 50)
        let elements = (0..<5).map { _ in makeElement(title: "Dup", role: "AXButton", frame: frame) }
        let result = deduplicator.deduplicate(elements)
        XCTAssertEqual(result.count, 1)
    }

    func testDifferentTitlesSameFrameNotDeduped() {
        let frame = CGRect(x: 0, y: 0, width: 100, height: 30)
        let e1 = makeElement(title: "Save", role: "AXButton", frame: frame)
        let e2 = makeElement(title: "Cancel", role: "AXButton", frame: frame)
        let result = deduplicator.deduplicate([e1, e2])
        XCTAssertEqual(result.count, 2)
    }
}

// MARK: - FilteredExtractionResult Tests

final class FilteredExtractionResultTests: XCTestCase {

    func testStructCreation() {
        let elements = [
            UIElement(title: "Test", role: "AXButton", frame: CGRect(x: 0, y: 0, width: 100, height: 30), isFromMainContent: true)
        ]
        let context = FilterContext(app: NSRunningApplication.current, url: nil, windowTitle: nil)
        let result = FilteredExtractionResult(
            elements: elements,
            startIndex: 5,
            context: context,
            originalCount: 10
        )

        XCTAssertEqual(result.elements.count, 1)
        XCTAssertEqual(result.startIndex, 5)
        XCTAssertEqual(result.originalCount, 10)
        XCTAssertEqual(result.elements[0].title, "Test")
    }
}

// MARK: - ExtractionProgressEvent Tests

final class ExtractionProgressEventTests: XCTestCase {

    func testExtractionStartedCase() {
        let event = ExtractionProgressEvent.extractionStarted(targetApp: "com.example")
        if case .extractionStarted(let app) = event {
            XCTAssertEqual(app, "com.example")
        } else {
            XCTFail("Expected extractionStarted")
        }
    }

    func testExtractionStartedNilApp() {
        let event = ExtractionProgressEvent.extractionStarted(targetApp: nil)
        if case .extractionStarted(let app) = event {
            XCTAssertNil(app)
        } else {
            XCTFail("Expected extractionStarted")
        }
    }

    func testExtractionCompletedCase() {
        let event = ExtractionProgressEvent.extractionCompleted(elementCount: 42, duration: 1.5)
        if case .extractionCompleted(let count, let duration) = event {
            XCTAssertEqual(count, 42)
            XCTAssertEqual(duration, 1.5, accuracy: 0.001)
        } else {
            XCTFail("Expected extractionCompleted")
        }
    }

    func testFilteringCompletedCase() {
        let event = ExtractionProgressEvent.filteringCompleted(originalCount: 100, filteredCount: 50)
        if case .filteringCompleted(let original, let filtered) = event {
            XCTAssertEqual(original, 100)
            XCTAssertEqual(filtered, 50)
        } else {
            XCTFail("Expected filteringCompleted")
        }
    }

    func testExtractionFailedCase() {
        let event = ExtractionProgressEvent.extractionFailed(error: .permissionDenied)
        if case .extractionFailed(let error) = event {
            XCTAssertEqual(error, .permissionDenied)
        } else {
            XCTFail("Expected extractionFailed")
        }
    }

    func testExtractionRetryingCase() {
        let event = ExtractionProgressEvent.extractionRetrying(attempt: 2, error: .extractionTimeout, delay: 0.2)
        if case .extractionRetrying(let attempt, let error, let delay) = event {
            XCTAssertEqual(attempt, 2)
            XCTAssertEqual(error, .extractionTimeout)
            XCTAssertEqual(delay, 0.2, accuracy: 0.001)
        } else {
            XCTFail("Expected extractionRetrying")
        }
    }
}

// MARK: - ExtractionCoordinator Observer Tests

/// Mock observer that tracks received events
private class MockObserver: ExtractionProgressObserver {
    var receivedEvents: [ExtractionProgressEvent] = []

    func extractionProgress(_ event: ExtractionProgressEvent) {
        receivedEvents.append(event)
    }
}

final class ExtractionCoordinatorObserverTests: XCTestCase {

    // We only test addObserver / removeObserver + weak ref cleanup.
    // Actual extraction requires AX permissions so not tested here.

    func testAddAndRemoveObserver() {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        let observer = MockObserver()
        coordinator.addObserver(observer)
        coordinator.removeObserver(observer)
        // No crash = success. Observer list is private, so we just verify no errors.
    }

    func testWeakReferenceCleanup() {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

        // Add observer in a scope so it gets deallocated
        autoreleasepool {
            let observer = MockObserver()
            coordinator.addObserver(observer)
        }

        // Adding another observer triggers cleanup of nil weak refs internally
        let observer2 = MockObserver()
        coordinator.addObserver(observer2)
        coordinator.removeObserver(observer2)
        // No crash = weak references cleaned up properly
    }
}
