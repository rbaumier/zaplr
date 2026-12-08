import XCTest
@testable import Zaplr

final class ElementTests: XCTestCase {
    func testInputModeShowsOnlyEditableElements() {
        let field = element("Name", role: "AXTextField", 0, 0, 50, 20, isEditable: true)
        let button = element("OK", 0, 0, 50, 20, isEditable: false)
        XCTAssertTrue(button.isVisible(in: .all))
        XCTAssertFalse(button.isVisible(in: .input))
        XCTAssertTrue(field.isVisible(in: .input))
    }

    func testIdentityWithoutAXNodeIsTitleAndFrame() {
        XCTAssertTrue(element("A", 0, 0, 10, 10).isSame(as: element("A", 0, 0, 10, 10)))
        XCTAssertFalse(element("A", 0, 0, 10, 10).isSame(as: element("B", 0, 0, 10, 10)))
        XCTAssertFalse(element("A", 0, 0, 10, 10).isSame(as: element("A", 1, 0, 10, 10)))
    }

    func testOverlapKeepsTheInteractiveElement() {
        let container = element("Card", role: "AXGroup", 0, 0, 100, 40)
        let button = element("Buy", 0, 0, 90, 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([container, button]).map(\.title), ["Buy"])
    }

    func testOverlapBetweenPeersKeepsTheLarger() {
        let small = element("Small", 0, 0, 90, 40)
        let large = element("Large", 0, 0, 100, 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([small, large]).map(\.title), ["Large"])
    }

    func testSmallElementInsideLargeOneIsKept() {
        let banner = element("Banner", role: "AXGroup", 0, 0, 1000, 100)
        let link = element("Home", role: "AXLink", 10, 10, 60, 20)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([banner, link]).count, 2)
    }

    func testLightOverlapKeepsBoth() {
        let a = element("A", 0, 0, 100, 40)
        let b = element("B", 70, 0, 100, 40)
        XCTAssertEqual(WebAreaExtractor.removingOverlaps([a, b]).count, 2)
    }

    func testRemovedElementNoLongerRemovesOthers() {
        let card = element("Card", role: "AXGroup", 0, 0, 100, 40)
        let button = element("Buy", 0, 0, 85, 40)
        // Covered by the card, but only 79% by the button that stays.
        let badge = element("Badge", role: "AXGroup", 30, 0, 70, 40)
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
        let elements = [element("Hacker News", role: "AXLink", 0, 0, 100, 20), element("Submit", 0, 30, 60, 20), element("Search", role: "AXTextField", 0, 60, 200, 20, aliases: ["query"])]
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
