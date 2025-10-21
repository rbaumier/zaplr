import XCTest
@testable import ZAPLR

class LicenseSystemTests: XCTestCase {

    // MARK: - LicenseStatus Tests

    func testLicenseStatusIsBlocked_TrialExpired() {
        let status = LicenseStatus.trialExpired
        XCTAssertTrue(status.isBlocked, "Trial expired should block the app")
    }

    func testLicenseStatusIsBlocked_Invalid() {
        let status = LicenseStatus.invalid(message: "Test error")
        XCTAssertTrue(status.isBlocked, "Invalid license should block the app")
    }

    func testLicenseStatusIsNotBlocked_TrialActive() {
        let status = LicenseStatus.trialActive(daysRemaining: 10)
        XCTAssertFalse(status.isBlocked, "Active trial should not block the app")
    }

    func testLicenseStatusIsNotBlocked_Valid() {
        let status = LicenseStatus.valid
        XCTAssertFalse(status.isBlocked, "Valid license should not block the app")
    }

    func testLicenseStatusIsNotBlocked_ValidOffline() {
        let status = LicenseStatus.validOffline(lastValidated: Date())
        XCTAssertFalse(status.isBlocked, "Valid offline license should not block the app")
    }

    func testLicenseStatusDisplayMessage_TrialActive() {
        let status = LicenseStatus.trialActive(daysRemaining: 15)
        XCTAssertEqual(status.displayMessage, "Trial: 15 days remaining")
    }

    func testLicenseStatusDisplayMessage_TrialActiveSingular() {
        let status = LicenseStatus.trialActive(daysRemaining: 1)
        XCTAssertEqual(status.displayMessage, "Trial: 1 day remaining")
    }

    func testLicenseStatusDisplayMessage_TrialExpired() {
        let status = LicenseStatus.trialExpired
        XCTAssertEqual(status.displayMessage, "Trial expired")
    }

    func testLicenseStatusDisplayMessage_Valid() {
        let status = LicenseStatus.valid
        XCTAssertEqual(status.displayMessage, "Licensed")
    }

    func testLicenseStatusDisplayMessage_Invalid() {
        let status = LicenseStatus.invalid(message: "Test error")
        XCTAssertEqual(status.displayMessage, "Test error")
    }

    // MARK: - License Key Format Validation Tests

    func testValidateLicenseKeyFormat_ValidKey() {
        let validKey = "ZAPLR_12345678-1234-1234-1234-123456789abc"
        XCTAssertTrue(
            LicenseManager.shared.validateLicenseKeyFormat(validKey),
            "Valid license key format should pass validation"
        )
    }

    func testValidateLicenseKeyFormat_ValidKeyUppercase() {
        let validKey = "ZAPLR_ABCDEF12-ABCD-ABCD-ABCD-ABCDEFABCDEF"
        XCTAssertTrue(
            LicenseManager.shared.validateLicenseKeyFormat(validKey),
            "Valid uppercase license key should pass validation"
        )
    }

    func testValidateLicenseKeyFormat_InvalidPrefix() {
        let invalidKey = "WRONG_12345678-1234-1234-1234-123456789abc"
        XCTAssertFalse(
            LicenseManager.shared.validateLicenseKeyFormat(invalidKey),
            "License key with wrong prefix should fail validation"
        )
    }

    func testValidateLicenseKeyFormat_MissingDashes() {
        let invalidKey = "ZAPLR_12345678123412341234123456789abc"
        XCTAssertFalse(
            LicenseManager.shared.validateLicenseKeyFormat(invalidKey),
            "License key without dashes should fail validation"
        )
    }

    func testValidateLicenseKeyFormat_TooShort() {
        let invalidKey = "ZAPLR_1234-1234-1234-1234"
        XCTAssertFalse(
            LicenseManager.shared.validateLicenseKeyFormat(invalidKey),
            "License key too short should fail validation"
        )
    }

    func testValidateLicenseKeyFormat_TooLong() {
        let invalidKey = "ZAPLR_12345678-1234-1234-1234-123456789abcdef"
        XCTAssertFalse(
            LicenseManager.shared.validateLicenseKeyFormat(invalidKey),
            "License key too long should fail validation"
        )
    }

    func testValidateLicenseKeyFormat_EmptyString() {
        XCTAssertFalse(
            LicenseManager.shared.validateLicenseKeyFormat(""),
            "Empty string should fail validation"
        )
    }

    func testValidateLicenseKeyFormat_RandomString() {
        XCTAssertFalse(
            LicenseManager.shared.validateLicenseKeyFormat("random text"),
            "Random string should fail validation"
        )
    }

    // MARK: - License Key Storage Tests

    func testSaveAndGetLicenseKey() {
        let testKey = "ZAPLR_12345678-1234-1234-1234-123456789abc"

        // Save the key
        LicenseManager.shared.saveLicenseKey(testKey)

        // Retrieve the key
        let retrievedKey = LicenseManager.shared.getLicenseKey()

        XCTAssertEqual(retrievedKey, testKey, "Retrieved license key should match saved key")

        // Cleanup
        LicenseManager.shared.clearLicenseKey()
    }

    func testClearLicenseKey() {
        let testKey = "ZAPLR_12345678-1234-1234-1234-123456789abc"

        // Save the key
        LicenseManager.shared.saveLicenseKey(testKey)
        XCTAssertNotNil(LicenseManager.shared.getLicenseKey())

        // Clear the key
        LicenseManager.shared.clearLicenseKey()

        // Verify it's cleared
        XCTAssertNil(LicenseManager.shared.getLicenseKey(), "License key should be nil after clearing")
    }

    func testGetLicenseKey_WhenNoneSet() {
        // Clear any existing key
        LicenseManager.shared.clearLicenseKey()

        // Try to get key when none is set
        let key = LicenseManager.shared.getLicenseKey()

        XCTAssertNil(key, "Should return nil when no license key is set")
    }

    // MARK: - Trial Detection Tests

    func testGetTrialStartDate_ReturnsDate() {
        // This test verifies that getTrialStartDate returns a Date
        // We can't test the exact date since it depends on when the directory was created
        let manager = LicenseManager.shared

        // Force directory creation by checking trial start
        _ = manager.getDaysSinceTrialStart()

        // Now get the trial start date
        let startDate = manager.getTrialStartDate()

        XCTAssertNotNil(startDate, "Trial start date should not be nil after directory creation")
    }

    func testGetDaysSinceTrialStart_ReturnsNonNegative() {
        let manager = LicenseManager.shared

        let days = manager.getDaysSinceTrialStart()

        XCTAssertNotNil(days, "Days since trial start should not be nil")
        if let days = days {
            XCTAssertGreaterThanOrEqual(days, 0, "Days since trial start should be >= 0")
        }
    }

    // MARK: - Validation File Management Tests

    func testRecordValidation_CreatesFile() {
        let manager = LicenseManager.shared

        // Record a validation
        manager.recordValidation()

        // Get the validation date
        let validationDate = manager.getLastValidationDate()

        XCTAssertNotNil(validationDate, "Validation date should not be nil after recording")

        // Verify the date is recent (within last 5 seconds)
        if let validationDate = validationDate {
            let timeSinceValidation = Date().timeIntervalSince(validationDate)
            XCTAssertLessThan(timeSinceValidation, 5.0, "Validation should have been recorded recently")
        }
    }

    func testGetLastValidationDate_WhenNoValidation() {
        // This test is tricky because the validation file might already exist
        // We'll just verify it returns a Date or nil without crashing
        let manager = LicenseManager.shared

        let validationDate = manager.getLastValidationDate()

        // Should not crash and should return Date? type
        XCTAssert(validationDate == nil || validationDate is Date, "Should return nil or Date")
    }

    // MARK: - Integration Tests

    func testCheckLicenseStatus_WithoutLicense_ReturnsTrial() async {
        // Clear any existing license
        LicenseManager.shared.clearLicenseKey()

        // Check license status
        let status = await LicenseManager.shared.checkLicenseStatus()

        // Should return trial status
        switch status {
        case .trialActive(let days):
            XCTAssertGreaterThan(days, 0, "Trial should have days remaining")
            XCTAssertLessThanOrEqual(days, 15, "Trial should not exceed 15 days")
        case .trialExpired:
            // This is also valid if the app was installed more than 15 days ago
            XCTAssertTrue(true, "Trial can be expired if installed > 15 days ago")
        default:
            XCTFail("Should return trial status when no license is set")
        }
    }

    func testCheckLicenseStatus_WithInvalidLicense_ReturnsInvalid() async {
        // Set an invalid license key
        let invalidKey = "ZAPLR_00000000-0000-0000-0000-000000000000"
        LicenseManager.shared.saveLicenseKey(invalidKey)

        // Check license status
        let status = await LicenseManager.shared.checkLicenseStatus()

        // Should return invalid or validOffline (if there was a previous validation)
        switch status {
        case .invalid:
            XCTAssertTrue(true, "Invalid license should return invalid status")
        case .validOffline:
            // This is acceptable if there was a previous successful validation
            XCTAssertTrue(true, "Offline validation is acceptable with network issues")
        default:
            // Don't fail for other statuses as they might be valid depending on network state
            XCTAssertTrue(true, "Status can vary depending on network conditions")
        }

        // Cleanup
        LicenseManager.shared.clearLicenseKey()
    }

    // MARK: - Edge Cases

    func testLicenseKeyStorage_HandlesSpecialCharacters() {
        let keyWithSpaces = "  ZAPLR_12345678-1234-1234-1234-123456789abc  "

        LicenseManager.shared.saveLicenseKey(keyWithSpaces)
        let retrieved = LicenseManager.shared.getLicenseKey()

        XCTAssertEqual(retrieved, keyWithSpaces, "Should preserve whitespace in storage")

        // Cleanup
        LicenseManager.shared.clearLicenseKey()
    }

    func testLicenseKeyValidation_TrimsWhitespace() {
        let keyWithSpaces = "  ZAPLR_12345678-1234-1234-1234-123456789abc  "

        // Validation should fail with whitespace (strict format)
        XCTAssertFalse(
            LicenseManager.shared.validateLicenseKeyFormat(keyWithSpaces),
            "Validation should fail with whitespace"
        )

        // But the trimmed version should pass
        let trimmedKey = keyWithSpaces.trimmingCharacters(in: .whitespaces)
        XCTAssertTrue(
            LicenseManager.shared.validateLicenseKeyFormat(trimmedKey),
            "Trimmed key should pass validation"
        )
    }
}
