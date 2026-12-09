import XCTest
@testable import Zaplr

final class HighlightOverlayTests: XCTestCase {
    func testScreenLocalIsIdentityOnThePrimaryScreen() {
        let rect = CGRect(x: 10, y: 20, width: 30, height: 40)
        let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)
        XCTAssertEqual(HighlightOverlay.screenLocal(rect, windowFrame: primary, primaryScreenHeight: 900), rect)
    }

    func testScreenLocalSubtractsTheScreenOrigin() {
        // A 1080-high screen right of a 900-high primary, top edges aligned: AX origin (1440, 0).
        let secondary = CGRect(x: 1440, y: -180, width: 1920, height: 1080)
        let rect = CGRect(x: 1500, y: 100, width: 30, height: 40)
        XCTAssertEqual(HighlightOverlay.screenLocal(rect, windowFrame: secondary, primaryScreenHeight: 900), CGRect(x: 60, y: 100, width: 30, height: 40))
        // A screen above the primary: AX y is negative.
        let above = CGRect(x: 0, y: 900, width: 1440, height: 900)
        XCTAssertEqual(HighlightOverlay.screenLocal(CGRect(x: 5, y: -800, width: 10, height: 10), windowFrame: above, primaryScreenHeight: 900), CGRect(x: 5, y: 100, width: 10, height: 10))
    }

    func testFramesAreLocalToTheVisibleFrameBelowTheMenuBar() {
        // A 900-high primary screen with a 37-point menu bar and a 70-point Dock.
        let visibleFrame = CGRect(x: 0, y: 70, width: 1440, height: 793)
        XCTAssertEqual(HighlightOverlay.screenLocal(CGRect(x: 10, y: 40, width: 30, height: 20), windowFrame: visibleFrame, primaryScreenHeight: 900),
                       CGRect(x: 10, y: 3, width: 30, height: 20))
    }
}
