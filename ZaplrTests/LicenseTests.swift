import XCTest
@testable import Zaplr

final class LicenseTests: XCTestCase {
    private let validKey = "ZAPLR-1234ABCD-5678-9ABC-DEF0-0123456789AB"

    func testWellFormedKeys() {
        XCTAssertTrue(License.isWellFormed(validKey))
        XCTAssertTrue(License.isWellFormed("ZAPLR-00000000-0000-0000-0000-000000000000"))
    }

    func testMalformedKeys() {
        for key in ["", "1234ABCD-5678-9ABC-DEF0-0123456789AB", "Zaplr-1234ABCD-5678-9ABC-DEF0-0123456789AB",
                    "ZAPLR-1234abcd-5678-9abc-def0-0123456789ab", "ZAPLR-1234ABCD-5678-9ABC-DEF0-0123456789A",
                    "ZAPLR-1234ABCD-5678-9ABC-DEF0-0123456789ABC", " \(validKey)", "ZAPLR-1234ABCD-5678-9ABC-0123456789AB",
                    "ZAPLR-1234ABCG-5678-9ABC-DEF0-0123456789AB"] {
            XCTAssertFalse(License.isWellFormed(key), key)
        }
    }

    func testMaskingHidesTheMiddleGroups() {
        XCTAssertEqual(License.masked(validKey), "ZAPLR-1234ABCD-****-****-****-0123456789AB")
        XCTAssertEqual(License.masked("not-a-key"), "not-a-key")
    }

    func testOnlyExpiredTrialAndInvalidKeysBlock() {
        XCTAssertFalse(LicenseStatus.trialActive(daysRemaining: 1).isBlocked)
        XCTAssertFalse(LicenseStatus.valid.isBlocked)
        XCTAssertFalse(LicenseStatus.validOffline(lastValidated: Date()).isBlocked)
        XCTAssertTrue(LicenseStatus.trialExpired.isBlocked)
        XCTAssertTrue(LicenseStatus.invalid(message: "revoked").isBlocked)
    }

    func testTrialMessagePluralization() {
        XCTAssertEqual(LicenseStatus.trialActive(daysRemaining: 1).displayMessage, "Trial: 1 day remaining")
        XCTAssertEqual(LicenseStatus.trialActive(daysRemaining: 5).displayMessage, "Trial: 5 days remaining")
    }
}
