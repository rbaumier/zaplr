import XCTest
@testable import Zaplr

final class ClickHandlerTests: XCTestCase {
    // Target spans x 100...300, y 100...150; center (200, 125); edge points sit 5 px inside.
    private let target = element("Target", x: 100, y: 100, width: 200, height: 50)

    private func point(for target: UIElement, among elements: [UIElement], isWebContent: Bool = false) -> CGPoint {
        ClickHandler.clickPoint(for: target, at: target.frame, among: elements, isWebContent: isWebContent)
    }

    func testCenterWhenNothingOverlaps() {
        XCTAssertEqual(point(for: target, among: [target, element("Far", x: 500, y: 500, width: 100, height: 30)]), CGPoint(x: 200, y: 125))
    }

    func testLeftEdgeWhenCenterIsCovered() {
        XCTAssertEqual(point(for: target, among: [target, element("Cover", x: 150, y: 90, width: 200, height: 70)]), CGPoint(x: 105, y: 125))
    }

    func testRightEdgeWhenLeftHalfIsCovered() {
        XCTAssertEqual(point(for: target, among: [target, element("Cover", x: 50, y: 50, width: 160, height: 150)]), CGPoint(x: 295, y: 125))
    }

    func testCenterWhenEveryCandidateIsCovered() {
        XCTAssertEqual(point(for: target, among: [target, element("Cover", x: 0, y: 0, width: 1000, height: 1000)]), CGPoint(x: 200, y: 125))
    }

    /// Narrower than the edge padding: every edge point falls outside the frame, so none may be chosen,
    /// although an exact cover leaves them uncovered.
    func testTinyTargetNeverGetsAnEdgePointOutsideItsFrame() {
        let tiny = element("Tiny", x: 10, y: 10, width: 4, height: 4)
        XCTAssertEqual(point(for: tiny, among: [tiny, element("Cover", x: 10, y: 10, width: 4, height: 4)]), CGPoint(x: 12, y: 12))
    }

    func testTargetIsNotItsOwnOverlap() {
        let twin = element("Target", x: 100, y: 100, width: 200, height: 50)
        XCTAssertEqual(point(for: target, among: [twin, element("Cover", x: 150, y: 90, width: 200, height: 70)]), CGPoint(x: 105, y: 125))
    }

    func testPointFollowsTheCurrentFrameNotTheExtractedOne() {
        let current = CGRect(x: 400, y: 300, width: 100, height: 40)
        XCTAssertEqual(ClickHandler.clickPoint(for: target, at: current, among: [target], isWebContent: false), CGPoint(x: 450, y: 320))
    }

    // Wrapped link spans x 100...300, y 100...180; inset 80 × 0.25 = 20 puts its top-right corner at (280, 120).
    private let wrappedLink = element("Card", role: "AXLink", x: 100, y: 100, width: 200, height: 80)

    func testWrappedWebLinkIsClickedAtItsTopRightCorner() {
        XCTAssertEqual(point(for: wrappedLink, among: [wrappedLink], isWebContent: true), CGPoint(x: 280, y: 120))
        XCTAssertEqual(point(for: wrappedLink, among: [wrappedLink], isWebContent: false), CGPoint(x: 200, y: 140), "only web content wraps links")
    }

    func testWrappedLinkCornerCoveredByANestedTargetFallsBackToAFreePoint() {
        let bookmark = element("Bookmark", x: 270, y: 110, width: 20, height: 20)
        XCTAssertEqual(point(for: wrappedLink, among: [wrappedLink, bookmark], isWebContent: true), CGPoint(x: 105, y: 140))
    }

    func testSameFrameDifferentTitleIsAnOverlap() {
        let other = element("Other", role: "AXLink", x: 100, y: 100, width: 200, height: 80)
        XCTAssertEqual(point(for: wrappedLink, among: [other], isWebContent: true), CGPoint(x: 200, y: 140), "the corner is covered")
    }

    // MARK: - Finder click count

    func testFinderDoubleClicksFileItemsOfEveryView() {
        for role in ["AXCell", "AXRow", "AXImage", "AXGroup"] {
            XCTAssertEqual(ClickHandler.finderClickCount(role: role, outlineIdentifier: nil), 2, "\(role) in icon/column/gallery view")
            XCTAssertEqual(ClickHandler.finderClickCount(role: role, outlineIdentifier: "ListView"), 2, "\(role) in list view")
        }
    }

    func testFinderSingleClicksSidebarItems() {
        XCTAssertEqual(ClickHandler.finderClickCount(role: "AXCell", outlineIdentifier: ""), 1)
        XCTAssertEqual(ClickHandler.finderClickCount(role: "AXRow", outlineIdentifier: "SidebarView"), 1)
    }

    func testFinderSingleClicksControls() {
        let controls = ["AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXTextField", "AXSlider", "AXTabGroup", "AXMenuButton", "AXDisclosureTriangle"]
        for role in controls {
            XCTAssertEqual(ClickHandler.finderClickCount(role: role, outlineIdentifier: nil), 1, role)
            XCTAssertEqual(ClickHandler.finderClickCount(role: role, outlineIdentifier: "ListView"), 1, role)
        }
    }
}
