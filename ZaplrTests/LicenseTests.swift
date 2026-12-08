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

    // MARK: - Polar answers

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func verdict(_ statusCode: Int?, _ json: String = "") -> License.Verdict {
        License.verdict(statusCode: statusCode, body: Data(json.utf8), now: now)
    }

    func testGrantedKeyIsValid() {
        XCTAssertEqual(verdict(200, #"{"status": "granted", "expires_at": null}"#), .granted)
        XCTAssertEqual(verdict(200, #"{"status": "granted"}"#), .granted)
        XCTAssertEqual(verdict(200, #"{"status": "granted", "expires_at": "2027-01-15T10:00:00.123456Z"}"#), .granted)
    }

    func testExpiredOrNonGrantedKeyIsRejected() {
        XCTAssertEqual(verdict(200, #"{"status": "granted", "expires_at": "2026-01-15T10:00:00Z"}"#), .rejected)
        XCTAssertEqual(verdict(200, #"{"status": "revoked", "expires_at": null}"#), .rejected)
        XCTAssertEqual(verdict(200, "not json"), .rejected)
    }

    func testClientErrorsRejectTheKey() {
        for code in [400, 401, 403, 404, 422] {
            XCTAssertEqual(verdict(code), .rejected, "\(code)")
        }
    }

    func testNetworkAndServerTroubleIsUnreachable() {
        for code in [nil, 429, 500, 502, 503] {
            guard case .unreachable = verdict(code) else { return XCTFail("\(String(describing: code))") }
        }
    }

    func testOfflineGraceLastsThirtyDaysFromLastValidation() {
        let day: TimeInterval = 86_400
        let recent = now.addingTimeInterval(-29 * day)
        XCTAssertEqual(License.offlineStatus(lastValidated: recent, now: now, reason: "Offline"), .validOffline(lastValidated: recent))
        XCTAssertTrue(License.offlineStatus(lastValidated: now.addingTimeInterval(-30 * day), now: now, reason: "Offline").isBlocked)
        XCTAssertTrue(License.offlineStatus(lastValidated: nil, now: now, reason: "Offline").isBlocked)
    }

    func testTrialMessagePluralization() {
        XCTAssertEqual(LicenseStatus.trialActive(daysRemaining: 1).displayMessage, "Trial: 1 day remaining")
        XCTAssertEqual(LicenseStatus.trialActive(daysRemaining: 5).displayMessage, "Trial: 5 days remaining")
    }
}
