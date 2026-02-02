import XCTest
@testable import Zaplr

final class ErrorHandlingTests: XCTestCase {

    // MARK: - Result.fromOptional

    func testFromOptionalWithNonNilValueReturnsSuccess() {
        let result: Result<String, AccessibilityError> = .fromOptional("hello", or: .noFocusedApp)

        switch result {
        case .success(let value):
            XCTAssertEqual(value, "hello")
        case .failure:
            XCTFail("Expected success, got failure")
        }
    }

    func testFromOptionalWithNilReturnsFailure() {
        let result: Result<String, AccessibilityError> = .fromOptional(nil, or: .noFocusedApp)

        switch result {
        case .success:
            XCTFail("Expected failure, got success")
        case .failure(let error):
            XCTAssertEqual(error.localizedDescription, AccessibilityError.noFocusedApp.localizedDescription)
        }
    }

    func testFromOptionalWithNilReturnsSpecificError() {
        let reason = "element disappeared"
        let result: Result<Int, AccessibilityError> = .fromOptional(nil, or: .invalidElement(reason: reason))

        if case .failure(let error) = result {
            XCTAssertTrue(error.localizedDescription.contains(reason))
        } else {
            XCTFail("Expected failure")
        }
    }

    // MARK: - Result.logFailure

    func testLogFailureOnSuccessReturnsSelf() {
        let result: Result<String, AccessibilityError> = .success("value")
        let returned = result.logFailure(context: "test")

        switch returned {
        case .success(let value):
            XCTAssertEqual(value, "value")
        case .failure:
            XCTFail("Expected success")
        }
    }

    func testLogFailureOnFailureReturnsSelf() {
        let result: Result<String, AccessibilityError> = .failure(.extractionTimeout)
        let returned = result.logFailure(context: "test context")

        switch returned {
        case .success:
            XCTFail("Expected failure")
        case .failure(let error):
            XCTAssertEqual(error.localizedDescription, AccessibilityError.extractionTimeout.localizedDescription)
        }
    }

    func testLogFailureWithoutContextDoesNotCrash() {
        let result: Result<Int, AccessibilityError> = .failure(.permissionDenied)
        let returned = result.logFailure()

        if case .success = returned {
            XCTFail("Expected failure")
        }
    }
}
