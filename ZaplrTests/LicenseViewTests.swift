import XCTest
@testable import Zaplr

/// Tests for maskLicenseKey in LicensePreferencesView
final class LicenseViewTests: XCTestCase {

    /// Create a LicensePreferencesView instance to call maskLicenseKey.
    /// The method only uses its parameter, not any @State properties.
    private func makeView() -> LicensePreferencesView {
        LicensePreferencesView()
    }

    // MARK: - maskLicenseKey tests

    func testMaskLicenseKey_validFormat() {
        let view = makeView()
        // Format: "Zaplr_xxxx-xxxx-xxxx-xxxx-xxxx" (5 parts, prefix starts with Zaplr_)
        let result = view.maskLicenseKey("Zaplr_ABCD-1234-EFGH-5678-WXYZ")
        XCTAssertEqual(result, "Zaplr_ABCD-****-****-****-WXYZ")
    }

    func testMaskLicenseKey_validFormatLong() {
        let view = makeView()
        let result = view.maskLicenseKey("Zaplr_abcdefgh-12345678-ijklmnop-qrstuvwx-yz123456")
        XCTAssertEqual(result, "Zaplr_abcdefgh-****-****-****-yz123456")
    }

    func testMaskLicenseKey_wrongPrefix_returnsUnchanged() {
        let view = makeView()
        // Doesn't start with Zaplr_ - returned as-is
        let result = view.maskLicenseKey("ABCD-1234-EFGH-5678-WXYZ")
        XCTAssertEqual(result, "ABCD-1234-EFGH-5678-WXYZ")
    }

    func testMaskLicenseKey_tooFewParts_returnsUnchanged() {
        let view = makeView()
        // Only 4 parts (needs 5)
        let result = view.maskLicenseKey("Zaplr_ABCD-1234-EFGH-5678")
        XCTAssertEqual(result, "Zaplr_ABCD-1234-EFGH-5678")
    }

    func testMaskLicenseKey_tooManyParts_returnsUnchanged() {
        let view = makeView()
        // 6 parts (needs exactly 5)
        let result = view.maskLicenseKey("Zaplr_ABCD-1234-EFGH-5678-WXYZ-EXTRA")
        XCTAssertEqual(result, "Zaplr_ABCD-1234-EFGH-5678-WXYZ-EXTRA")
    }

    func testMaskLicenseKey_emptyString_returnsUnchanged() {
        let view = makeView()
        let result = view.maskLicenseKey("")
        XCTAssertEqual(result, "")
    }

    func testMaskLicenseKey_shortKey_returnsUnchanged() {
        let view = makeView()
        let result = view.maskLicenseKey("abc")
        XCTAssertEqual(result, "abc")
    }

    func testMaskLicenseKey_noDashes_returnsUnchanged() {
        let view = makeView()
        let result = view.maskLicenseKey("Zaplr_ABCDEFGH12345678")
        XCTAssertEqual(result, "Zaplr_ABCDEFGH12345678")
    }
}
