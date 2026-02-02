import XCTest
@testable import Zaplr

final class LicenseStatusTests: XCTestCase {

    // MARK: - isBlocked

    func testTrialActiveIsNotBlocked() {
        let status = LicenseStatus.trialActive(daysRemaining: 10)
        XCTAssertFalse(status.isBlocked)
    }

    func testTrialActiveOneDay_isNotBlocked() {
        let status = LicenseStatus.trialActive(daysRemaining: 1)
        XCTAssertFalse(status.isBlocked)
    }

    func testTrialExpiredIsBlocked() {
        let status = LicenseStatus.trialExpired
        XCTAssertTrue(status.isBlocked)
    }

    func testValidIsNotBlocked() {
        let status = LicenseStatus.valid
        XCTAssertFalse(status.isBlocked)
    }

    func testValidOfflineIsNotBlocked() {
        let status = LicenseStatus.validOffline(lastValidated: Date())
        XCTAssertFalse(status.isBlocked)
    }

    func testInvalidIsBlocked() {
        let status = LicenseStatus.invalid(message: "Bad key")
        XCTAssertTrue(status.isBlocked)
    }

    // MARK: - displayMessage

    func testTrialActivePlural() {
        let status = LicenseStatus.trialActive(daysRemaining: 5)
        XCTAssertEqual(status.displayMessage, "Trial: 5 days remaining")
    }

    func testTrialActiveSingular() {
        let status = LicenseStatus.trialActive(daysRemaining: 1)
        XCTAssertEqual(status.displayMessage, "Trial: 1 day remaining")
    }

    func testTrialActiveZeroDays() {
        let status = LicenseStatus.trialActive(daysRemaining: 0)
        XCTAssertEqual(status.displayMessage, "Trial: 0 days remaining")
    }

    func testTrialExpiredMessage() {
        let status = LicenseStatus.trialExpired
        XCTAssertEqual(status.displayMessage, "Trial expired")
    }

    func testValidMessage() {
        let status = LicenseStatus.valid
        XCTAssertEqual(status.displayMessage, "Licensed")
    }

    func testValidOfflineMessage() {
        let date = Date(timeIntervalSince1970: 1_700_000_000) // Nov 14, 2023
        let status = LicenseStatus.validOffline(lastValidated: date)

        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        let expectedDate = formatter.string(from: date)

        XCTAssertEqual(status.displayMessage, "Licensed (offline, last validated: \(expectedDate))")
    }

    func testInvalidMessage() {
        let status = LicenseStatus.invalid(message: "Revoked")
        XCTAssertEqual(status.displayMessage, "Revoked")
    }

    func testInvalidEmptyMessage() {
        let status = LicenseStatus.invalid(message: "")
        XCTAssertEqual(status.displayMessage, "")
    }
}

final class LicenseKeyFormatTests: XCTestCase {

    private let manager = LicenseManager.shared

    // MARK: - Valid formats

    func testValidFormat() {
        let key = "ZAPLR-12345678-ABCD-EF01-2345-6789ABCDEF01"
        XCTAssertTrue(manager.validateLicenseKeyFormat(key))
    }

    func testValidFormatAllZeros() {
        let key = "ZAPLR-00000000-0000-0000-0000-000000000000"
        XCTAssertTrue(manager.validateLicenseKeyFormat(key))
    }

    func testValidFormatAllF() {
        let key = "ZAPLR-FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF"
        XCTAssertTrue(manager.validateLicenseKeyFormat(key))
    }

    // MARK: - Invalid formats

    func testEmptyString() {
        XCTAssertFalse(manager.validateLicenseKeyFormat(""))
    }

    func testMissingPrefix() {
        let key = "12345678-ABCD-EF01-2345-6789ABCDEF01"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testWrongPrefix() {
        let key = "WRONG-12345678-ABCD-EF01-2345-6789ABCDEF01"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testLowercaseHex() {
        let key = "ZAPLR-12345678-abcd-ef01-2345-6789abcdef01"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testTooShort() {
        let key = "ZAPLR-1234-ABCD"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testTooLong() {
        let key = "ZAPLR-12345678-ABCD-EF01-2345-6789ABCDEF01-EXTRA"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testRandomGarbage() {
        XCTAssertFalse(manager.validateLicenseKeyFormat("not-a-license-key"))
    }

    func testLowercasePrefix() {
        let key = "zaplr-12345678-ABCD-EF01-2345-6789ABCDEF01"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testSpacesInKey() {
        let key = "ZAPLR 12345678 ABCD EF01 2345 6789ABCDEF01"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testExtraWhitespace() {
        let key = " ZAPLR-12345678-ABCD-EF01-2345-6789ABCDEF01 "
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testMissingSections() {
        let key = "ZAPLR-12345678-ABCD-EF01"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testSectionWrongLength() {
        // First hex section has 7 chars instead of 8
        let key = "ZAPLR-1234567-ABCD-EF01-2345-6789ABCDEF01"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }

    func testNonHexChars() {
        let key = "ZAPLR-GHIJKLMN-ABCD-EF01-2345-6789ABCDEF01"
        XCTAssertFalse(manager.validateLicenseKeyFormat(key))
    }
}
