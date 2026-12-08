import XCTest
@testable import Zaplr

final class ClickHandlerTests: XCTestCase {
    // Target spans x 100...300, y 100...150; center (200, 125); edge points sit 5 px inside.
    private let target = element("Target", 100, 100, 200, 50)

    func testCenterWhenNothingOverlaps() {
        let point = ClickHandler.safeClickPoint(for: target, among: [target, element("Far", 500, 500, 100, 30)])
        XCTAssertEqual(point, CGPoint(x: 200, y: 125))
    }

    func testLeftEdgeWhenCenterIsCovered() {
        let point = ClickHandler.safeClickPoint(for: target, among: [target, element("Cover", 150, 90, 200, 70)])
        XCTAssertEqual(point, CGPoint(x: 105, y: 125))
    }

    func testRightEdgeWhenLeftHalfIsCovered() {
        let point = ClickHandler.safeClickPoint(for: target, among: [target, element("Cover", 50, 50, 160, 150)])
        XCTAssertEqual(point, CGPoint(x: 295, y: 125))
    }

    func testCenterWhenEveryCandidateIsCovered() {
        let point = ClickHandler.safeClickPoint(for: target, among: [target, element("Cover", 0, 0, 1000, 1000)])
        XCTAssertEqual(point, CGPoint(x: 200, y: 125))
    }

    func testTinyTargetFallsBackToCenter() {
        let tiny = element("Tiny", 10, 10, 6, 6)
        let point = ClickHandler.safeClickPoint(for: tiny, among: [tiny, element("Cover", 0, 0, 20, 20)])
        XCTAssertEqual(point, CGPoint(x: 13, y: 13))
    }

    func testTargetIsNotItsOwnOverlap() {
        let twin = element("Target", 100, 100, 200, 50)
        XCTAssertEqual(ClickHandler.safeClickPoint(for: target, among: [twin]), CGPoint(x: 200, y: 125))
    }

    func testSameFrameDifferentTitleIsAnOverlap() {
        let other = element("Other", 100, 100, 200, 50)
        XCTAssertEqual(ClickHandler.safeClickPoint(for: target, among: [other]), CGPoint(x: 200, y: 125), "every candidate is covered")
        let partial = element("Other", 150, 90, 200, 70)
        XCTAssertEqual(ClickHandler.safeClickPoint(for: target, among: [partial]), CGPoint(x: 105, y: 125))
    }
}
