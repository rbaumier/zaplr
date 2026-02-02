import XCTest
@testable import Zaplr

/// Tests for errorIcon, errorTitle, errorMessage computed properties on ErrorView
final class ErrorViewTests: XCTestCase {

    /// Helper to create an ErrorView for a given error
    private func makeErrorView(_ error: AccessibilityError) -> ErrorView {
        ErrorView(
            error: error,
            onOpenPreferences: {},
            onRetry: {}
        )
    }

    // MARK: - errorIcon tests

    func testErrorIcon_permissionDenied() {
        XCTAssertEqual(makeErrorView(.permissionDenied).errorIcon, "lock.shield")
    }

    func testErrorIcon_noFocusedApp() {
        XCTAssertEqual(makeErrorView(.noFocusedApp).errorIcon, "app.dashed")
    }

    func testErrorIcon_extractionTimeout() {
        XCTAssertEqual(makeErrorView(.extractionTimeout).errorIcon, "clock.badge.exclamationmark")
    }

    func testErrorIcon_invalidElement() {
        XCTAssertEqual(makeErrorView(.invalidElement(reason: "bad")).errorIcon, "exclamationmark.triangle")
    }

    func testErrorIcon_attributeAccessFailed() {
        XCTAssertEqual(
            makeErrorView(.attributeAccessFailed(attribute: "title", element: "btn")).errorIcon,
            "xmark.circle"
        )
    }

    func testErrorIcon_systemError() {
        let err = NSError(domain: "test", code: 1)
        XCTAssertEqual(makeErrorView(.systemError(underlying: err)).errorIcon, "exclamationmark.octagon")
    }

    func testErrorIcon_memoryPressure() {
        XCTAssertEqual(makeErrorView(.memoryPressure(availableMemory: 100)).errorIcon, "memorychip")
    }

    func testErrorIcon_targetAppNotRunning() {
        XCTAssertEqual(makeErrorView(.targetAppNotRunning(bundleID: "com.app")).errorIcon, "app.dashed")
    }

    func testErrorIcon_targetAppTerminated() {
        XCTAssertEqual(makeErrorView(.targetAppTerminated(bundleID: "com.app")).errorIcon, "app.dashed")
    }

    func testErrorIcon_cacheExpired() {
        XCTAssertEqual(makeErrorView(.cacheExpired).errorIcon, "arrow.clockwise")
    }

    func testErrorIcon_cacheCorrupted() {
        XCTAssertEqual(makeErrorView(.cacheCorrupted).errorIcon, "arrow.clockwise")
    }

    // MARK: - errorTitle tests

    func testErrorTitle_permissionDenied() {
        XCTAssertEqual(makeErrorView(.permissionDenied).errorTitle, "Accessibility Permission Required")
    }

    func testErrorTitle_noFocusedApp() {
        XCTAssertEqual(makeErrorView(.noFocusedApp).errorTitle, "No Application Focused")
    }

    func testErrorTitle_extractionTimeout() {
        XCTAssertEqual(makeErrorView(.extractionTimeout).errorTitle, "Extraction Timeout")
    }

    func testErrorTitle_invalidElement() {
        XCTAssertEqual(makeErrorView(.invalidElement(reason: "x")).errorTitle, "Invalid Element")
    }

    func testErrorTitle_attributeAccessFailed() {
        XCTAssertEqual(
            makeErrorView(.attributeAccessFailed(attribute: "a", element: "b")).errorTitle,
            "Attribute Access Failed"
        )
    }

    func testErrorTitle_systemError() {
        let err = NSError(domain: "test", code: 1)
        XCTAssertEqual(makeErrorView(.systemError(underlying: err)).errorTitle, "System Error")
    }

    func testErrorTitle_memoryPressure() {
        XCTAssertEqual(makeErrorView(.memoryPressure(availableMemory: 0)).errorTitle, "Memory Pressure")
    }

    func testErrorTitle_targetAppNotRunning() {
        XCTAssertEqual(makeErrorView(.targetAppNotRunning(bundleID: "x")).errorTitle, "Application Not Running")
    }

    func testErrorTitle_targetAppTerminated() {
        XCTAssertEqual(makeErrorView(.targetAppTerminated(bundleID: "x")).errorTitle, "Application Terminated")
    }

    func testErrorTitle_cacheExpired() {
        XCTAssertEqual(makeErrorView(.cacheExpired).errorTitle, "Cache Expired")
    }

    func testErrorTitle_cacheCorrupted() {
        XCTAssertEqual(makeErrorView(.cacheCorrupted).errorTitle, "Cache Corrupted")
    }

    // MARK: - errorMessage tests (delegates to localizedDescription)

    func testErrorMessage_permissionDenied() {
        let view = makeErrorView(.permissionDenied)
        XCTAssertTrue(view.errorMessage.contains("Accessibility permission denied"))
    }

    func testErrorMessage_noFocusedApp() {
        let view = makeErrorView(.noFocusedApp)
        XCTAssertTrue(view.errorMessage.contains("No focused application"))
    }

    func testErrorMessage_extractionTimeout() {
        let view = makeErrorView(.extractionTimeout)
        XCTAssertTrue(view.errorMessage.contains("timed out"))
    }

    func testErrorMessage_invalidElement() {
        let view = makeErrorView(.invalidElement(reason: "test reason"))
        XCTAssertTrue(view.errorMessage.contains("test reason"))
    }

    func testErrorMessage_cacheExpired() {
        let view = makeErrorView(.cacheExpired)
        XCTAssertTrue(view.errorMessage.contains("expired"))
    }

    func testErrorMessage_cacheCorrupted() {
        let view = makeErrorView(.cacheCorrupted)
        XCTAssertTrue(view.errorMessage.contains("corrupted"))
    }
}
