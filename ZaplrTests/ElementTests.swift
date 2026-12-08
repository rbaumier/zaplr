import XCTest
@testable import Zaplr

final class ElementTests: XCTestCase {
    func testInputModeShowsOnlyEditableElements() {
        let field = element("Name", role: "AXTextField", x: 0, y: 0, width: 50, height: 20, isEditable: true)
        let button = element("OK", x: 0, y: 0, width: 50, height: 20, isEditable: false)
        XCTAssertTrue(button.isVisible(in: .all))
        XCTAssertFalse(button.isVisible(in: .input))
        XCTAssertTrue(field.isVisible(in: .input))
    }

    func testIdentityWithoutAXNodeIsTitleAndFrame() {
        XCTAssertTrue(element("A", x: 0, y: 0, width: 10, height: 10).isSame(as: element("A", x: 0, y: 0, width: 10, height: 10)))
        XCTAssertFalse(element("A", x: 0, y: 0, width: 10, height: 10).isSame(as: element("B", x: 0, y: 0, width: 10, height: 10)))
        XCTAssertFalse(element("A", x: 0, y: 0, width: 10, height: 10).isSame(as: element("A", x: 1, y: 0, width: 10, height: 10)))
    }

    func testOverlapKeepsTheInteractiveElement() {
        let container = element("Card", role: "AXGroup", x: 0, y: 0, width: 100, height: 40)
        let button = element("Buy", x: 0, y: 0, width: 90, height: 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([container, button]).map(\.title), ["Buy"])
    }

    func testOverlapBetweenPeersKeepsTheLarger() {
        let small = element("Small", x: 0, y: 0, width: 90, height: 40)
        let large = element("Large", x: 0, y: 0, width: 100, height: 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([small, large]).map(\.title), ["Large"])
    }

    func testSmallElementInsideLargeOneIsKept() {
        let banner = element("Banner", role: "AXGroup", x: 0, y: 0, width: 1000, height: 100)
        let link = element("Home", role: "AXLink", x: 10, y: 10, width: 60, height: 20)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([banner, link]).count, 2)
    }

    func testLightOverlapKeepsBoth() {
        let a = element("A", x: 0, y: 0, width: 100, height: 40)
        let b = element("B", x: 70, y: 0, width: 100, height: 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([a, b]).count, 2)
    }

    func testRemovedElementNoLongerRemovesOthers() {
        let card = element("Card", role: "AXGroup", x: 0, y: 0, width: 100, height: 40)
        let button = element("Buy", x: 0, y: 0, width: 85, height: 40)
        // Covered by the card, but only 79% by the button that stays.
        let badge = element("Badge", role: "AXGroup", x: 30, y: 0, width: 70, height: 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([card, button, badge]).map(\.title), ["Buy", "Badge"])
    }

    func testGoogleFilterAppliesToSearchPagesOnly() {
        XCTAssertTrue(GoogleSearchFilter.applies(to: "https://www.google.com/search?q=zaplr"))
        XCTAssertTrue(GoogleSearchFilter.applies(to: "https://www.google.fr/search?q=zaplr"))
        XCTAssertTrue(GoogleSearchFilter.applies(to: "https://google.co.uk/search?q=zaplr"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: "https://www.google.com/maps"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: "https://github.com/search?q=google.com"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: "https://www.bing.com/search?q=google.fr"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: "https://www.google.com/searchbox"))
        XCTAssertFalse(GoogleSearchFilter.applies(to: nil))
    }

    func testSearchThroughRust() {
        let elements = [element("Hacker News", role: "AXLink", x: 0, y: 0, width: 100, height: 20), element("Submit", x: 0, y: 30, width: 60, height: 20), element("Search", role: "AXTextField", x: 0, y: 60, width: 200, height: 20, aliases: ["query"])]
        XCTAssertEqual(Rust.search("", in: elements, focusedIndex: 0).count, 3)
        XCTAssertEqual(Rust.search("submit", in: elements, focusedIndex: 0).map(\.title), ["Submit"])
        XCTAssertEqual(Rust.search("query", in: elements, focusedIndex: 0).map(\.title), ["Search"], "aliases are searchable")
    }

    func testSpatialNavigationThroughRust() {
        let frames = [CGRect(x: 0, y: 0, width: 50, height: 20), CGRect(x: 0, y: 100, width: 50, height: 20)]
        XCTAssertEqual(Rust.neighbor(of: 0, in: frames, direction: .down), 1)
        XCTAssertNil(Rust.neighbor(of: 0, in: frames, direction: .up))
    }
}
