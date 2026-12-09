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

    // MARK: - Clipped frames

    /// Extracted visible frame y 100...150 of a row whose full frame (y 80...150) runs under a table header.
    func testClickPointStaysInTheVisiblePartOfAClippedFrame() {
        let full = CGRect(x: 100, y: 80, width: 200, height: 70)
        XCTAssertEqual(ClickHandler.clickPoint(for: target, at: full, among: [target], isWebContent: false), CGPoint(x: 200, y: 125))
    }

    func testClickPointFollowsAClippedElementThatScrolled() {
        let scrolledDown = CGRect(x: 100, y: 120, width: 200, height: 70)
        XCTAssertEqual(ClickHandler.clickPoint(for: target, at: scrolledDown, among: [target], isWebContent: false), CGPoint(x: 200, y: 135))
    }

    // MARK: - Hit acceptance
    // Chains run from a node up to the application: "app" > "window" > … Node names stand for AX elements.

    private func accepts(hit: [String], target: [String], others: Set<String> = [], web: Bool, containsPoint: Bool = true) -> Bool {
        ClickHandler.acceptsHit(hitChain: hit, targetChain: target, others: others, isWebContent: web, hitContainsPoint: containsPoint)
    }

    private let tab = ["tab", "tabGroup", "toolbar", "window", "app"]

    func testTargetAndItsDescendantsAreAccepted() {
        for web in [false, true] {
            XCTAssertTrue(accepts(hit: ["tab"], target: tab, web: web))
            XCTAssertTrue(accepts(hit: ["label", "tab"], target: tab, web: web))
        }
    }

    /// Helium: a tab hit-tests to the tab strip, a group outside its parent chain.
    func testNativeTargetAcceptsAnotherNodeOfItsWindow() {
        XCTAssertTrue(accepts(hit: ["tabStrip", "toolbar"], target: tab, web: false))
    }

    /// Finder: a column header hit-tests to a twin button with the same frame under another parent.
    func testNativeTargetAcceptsATwinUnderAnotherParent() {
        let header = ["sortButton", "outline", "scrollArea", "window", "app"]
        XCTAssertTrue(accepts(hit: ["twinButton", "group", "window"], target: header, web: false))
    }

    func testNativeTargetAcceptsAnAncestorContainingThePoint() {
        XCTAssertTrue(accepts(hit: ["tabGroup"], target: tab, web: false))
        XCTAssertFalse(accepts(hit: ["tabGroup"], target: tab, web: false, containsPoint: false))
    }

    func testNativeHitMustContainThePoint() {
        XCTAssertFalse(accepts(hit: ["tabStrip", "toolbar"], target: tab, web: false, containsPoint: false))
    }

    func testNativeHitInAnotherWindowIsRefused() {
        XCTAssertFalse(accepts(hit: ["button", "otherWindow", "app"], target: tab, web: false))
    }

    func testWebContentOnlyAcceptsTheTargetOrItsDescendants() {
        let link = ["link", "webArea", "scrollArea", "window", "app"]
        XCTAssertFalse(accepts(hit: ["banner", "webArea"], target: link, web: true), "a cookie banner covers the link")
        XCTAssertFalse(accepts(hit: ["webArea"], target: link, web: true), "an ancestor")
        XCTAssertFalse(accepts(hit: ["banner", "webArea", "scrollArea", "window", "app"], target: ["link"], web: true), "the caller passes only the target")
    }

    /// K14: every free point is covered, so the center lands on a bookmark button nested in the card link.
    func testHitInsideAnotherTargetNestedInTheTargetIsRefused() {
        let card = ["card", "webArea", "window", "app"]
        for web in [false, true] {
            XCTAssertFalse(accepts(hit: ["bookmark", "card"], target: card, others: ["bookmark"], web: web))
            XCTAssertFalse(accepts(hit: ["icon", "bookmark", "card"], target: card, others: ["bookmark"], web: web))
        }
    }

    /// Finder extracts both header twins: the one hit is accepted although it is another target.
    func testNativeTargetAcceptsAnExtractedTwinInItsWindow() {
        let header = ["sortButton", "outline", "scrollArea", "window", "app"]
        XCTAssertTrue(accepts(hit: ["twinButton", "group", "window"], target: header, others: ["twinButton"], web: false))
    }

    func testWebHitInsideASiblingTargetIsRefused() {
        let link = ["link", "webArea", "window", "app"]
        XCTAssertFalse(accepts(hit: ["label", "otherLink", "webArea"], target: link, others: ["otherLink"], web: true))
    }

    /// A row that is itself a target contains the hit and the target: it does not cover the target.
    func testATargetContainingBothIsNotACover() {
        let cell = ["cell", "row", "table", "window", "app"]
        XCTAssertTrue(accepts(hit: ["text", "row"], target: cell, others: ["row"], web: false))
        XCTAssertTrue(accepts(hit: ["row"], target: cell, others: ["row"], web: false))
    }

    func testEmptyChainsAreRefused() {
        XCTAssertFalse(accepts(hit: [], target: tab, web: false))
        XCTAssertFalse(accepts(hit: ["tab"], target: [], web: false))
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
