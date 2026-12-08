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
        XCTAssertEqual(Rust.search("", in: elements, focusedIndex: nil), [0, 1, 2])
        XCTAssertEqual(Rust.search("submit", in: elements, focusedIndex: nil), [1])
        XCTAssertEqual(Rust.search("query", in: elements, focusedIndex: nil), [2], "aliases are searchable")
    }

    func testAliasContainingSeparatorStaysWhole() {
        let elements = [element("Link", role: "AXLink", 0, 0, 100, 20, aliases: ["Home|Acme", "Docs"]), element("Pricing", role: "AXLink", 0, 30, 100, 20, aliases: ["Plans"])]
        XCTAssertEqual(Rust.search("home|acme", in: elements, focusedIndex: nil), [0])
        XCTAssertEqual(Rust.search("plans", in: elements, focusedIndex: nil), [1], "aliases stay with their element")
    }

    func testContextualSearchThroughRust() {
        let elements = [element("Helm 4.0", role: "AXLink", 0, 0, 100, 20), element("94 comments", role: "AXLink", 280, 23, 80, 14), element("Other", role: "AXLink", 0, 300, 100, 20), element("573 comments", role: "AXLink", 270, 300, 87, 14)]
        XCTAssertEqual(Rust.search("helm comment", in: elements, focusedIndex: 0), [1])
        XCTAssertEqual(Rust.search("other comment", in: elements, focusedIndex: 2), [3])
        XCTAssertEqual(Rust.search("helm comment", in: elements, focusedIndex: nil), [], "no context, no contextual results")
    }

    func testSpatialNavigationThroughRust() {
        let elements = [element("Top", 0, 0, 50, 20), element("Bottom", 0, 100, 50, 20)]
        XCTAssertEqual(Rust.neighbor(of: 0, in: elements, direction: .down), 1)
        XCTAssertNil(Rust.neighbor(of: 0, in: elements, direction: .up))
        XCTAssertEqual(Rust.neighbor(of: nil, in: elements, direction: .up), 1, "without a selection, starts from a corner")
    }

    func testPlaceLabelsKeepsColumnOrder() {
        // Every field distinct, so a swapped column moves the result.
        let label = (anchor: CGPoint(x: 100, y: 200), iconSize: CGSize(width: 30, height: 10), labelSize: CGSize(width: 40, height: 16))
        let positions = Rust.placeLabels(screenSize: CGSize(width: 1000, height: 800), labels: [label])
        XCTAssertEqual(positions.map(\.point), [CGPoint(x: 80, y: 192)])
        XCTAssertEqual(positions.map(\.isDefaultPosition), [true])
    }
}
