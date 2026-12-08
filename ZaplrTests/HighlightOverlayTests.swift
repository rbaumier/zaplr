import XCTest
@testable import Zaplr

final class HighlightOverlayTests: XCTestCase {
    func testScreenLocalIsIdentityOnThePrimaryScreen() {
        let rect = CGRect(x: 10, y: 20, width: 30, height: 40)
        let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)
        XCTAssertEqual(HighlightOverlay.screenLocal(rect, screenFrame: primary, primaryScreenHeight: 900), rect)
    }

    func testScreenLocalSubtractsTheScreenOrigin() {
        // A 1080-high screen right of a 900-high primary, top edges aligned: AX origin (1440, 0).
        let secondary = CGRect(x: 1440, y: -180, width: 1920, height: 1080)
        let rect = CGRect(x: 1500, y: 100, width: 30, height: 40)
        XCTAssertEqual(HighlightOverlay.screenLocal(rect, screenFrame: secondary, primaryScreenHeight: 900), CGRect(x: 60, y: 100, width: 30, height: 40))
        // A screen above the primary: AX y is negative.
        let above = CGRect(x: 0, y: 900, width: 1440, height: 900)
        XCTAssertEqual(HighlightOverlay.screenLocal(CGRect(x: 5, y: -800, width: 10, height: 10), screenFrame: above, primaryScreenHeight: 900), CGRect(x: 5, y: 100, width: 10, height: 10))
    }
}
