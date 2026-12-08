import XCTest
@testable import Zaplr

final class ClickHandlerTests: XCTestCase {
    // Target spans x 100...300, y 100...150; center (200, 125); edge points sit 5 px inside.
    private let target = element("Target", x: 100, y: 100, width: 200, height: 50)

    func testCenterWhenNothingOverlaps() {
        let point = ClickHandler.clickPoint(for: target, among: [target, element("Far", x: 500, y: 500, width: 100, height: 30)], isBrowser: false)
        XCTAssertEqual(point, CGPoint(x: 200, y: 125))
    }

    func testLeftEdgeWhenCenterIsCovered() {
        let point = ClickHandler.clickPoint(for: target, among: [target, element("Cover", x: 150, y: 90, width: 200, height: 70)], isBrowser: false)
        XCTAssertEqual(point, CGPoint(x: 105, y: 125))
    }

    func testRightEdgeWhenLeftHalfIsCovered() {
        let point = ClickHandler.clickPoint(for: target, among: [target, element("Cover", x: 50, y: 50, width: 160, height: 150)], isBrowser: false)
        XCTAssertEqual(point, CGPoint(x: 295, y: 125))
    }

    func testCenterWhenEveryCandidateIsCovered() {
        let point = ClickHandler.clickPoint(for: target, among: [target, element("Cover", x: 0, y: 0, width: 1000, height: 1000)], isBrowser: false)
        XCTAssertEqual(point, CGPoint(x: 200, y: 125))
    }

    func testTinyTargetFallsBackToCenter() {
        let tiny = element("Tiny", x: 10, y: 10, width: 6, height: 6)
        let point = ClickHandler.clickPoint(for: tiny, among: [tiny, element("Cover", x: 0, y: 0, width: 20, height: 20)], isBrowser: false)
        XCTAssertEqual(point, CGPoint(x: 13, y: 13))
    }

    func testTargetIsNotItsOwnOverlap() {
        let twin = element("Target", x: 100, y: 100, width: 200, height: 50)
        XCTAssertEqual(ClickHandler.clickPoint(for: target, among: [twin], isBrowser: false), CGPoint(x: 200, y: 125))
    }

    func testSameFrameDifferentTitleIsAnOverlap() {
        let other = element("Other", x: 100, y: 100, width: 200, height: 50)
        XCTAssertEqual(ClickHandler.clickPoint(for: target, among: [other], isBrowser: false), CGPoint(x: 200, y: 125), "every candidate is covered")
        let partial = element("Other", x: 150, y: 90, width: 200, height: 70)
        XCTAssertEqual(ClickHandler.clickPoint(for: target, among: [partial], isBrowser: false), CGPoint(x: 105, y: 125))
    }

    // Wrapped link spans x 100...300, y 100...180; inset 80 × 0.25 = 20 puts its top-right corner at (280, 120).
    private let wrappedLink = element("Card", role: "AXLink", x: 100, y: 100, width: 200, height: 80)

    func testWrappedBrowserLinkIsClickedAtItsTopRightCorner() {
        XCTAssertEqual(ClickHandler.clickPoint(for: wrappedLink, among: [wrappedLink], isBrowser: true), CGPoint(x: 280, y: 120))
        XCTAssertEqual(ClickHandler.clickPoint(for: wrappedLink, among: [wrappedLink], isBrowser: false), CGPoint(x: 200, y: 140), "only browsers wrap links")
    }

    func testWrappedLinkCornerCoveredByANestedTargetFallsBackToAFreePoint() {
        let bookmark = element("Bookmark", x: 270, y: 110, width: 20, height: 20)
        XCTAssertEqual(ClickHandler.clickPoint(for: wrappedLink, among: [wrappedLink, bookmark], isBrowser: true), CGPoint(x: 105, y: 140))
    }
}
