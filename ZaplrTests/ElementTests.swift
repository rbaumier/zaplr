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
        let index = Rust.SearchIndex(elements)
        XCTAssertEqual(index.search(""), [0, 1, 2])
        XCTAssertEqual(index.search("submit"), [1])
        XCTAssertEqual(index.search("query"), [2], "aliases are searchable")
        XCTAssertEqual(Rust.SearchIndex([]).search(""), [])
    }

    func testAliasContainingSeparatorStaysWhole() {
        let elements = [element("Link", role: "AXLink", x: 0, y: 0, width: 100, height: 20, aliases: ["Home|Acme", "Docs"]), element("Pricing", role: "AXLink", x: 0, y: 30, width: 100, height: 20, aliases: ["Plans"])]
        let index = Rust.SearchIndex(elements)
        XCTAssertEqual(index.search("home|acme"), [0])
        XCTAssertEqual(index.search("plans"), [1], "aliases stay with their element")
    }

    func testContextualSearchThroughRust() {
        let elements = [element("Helm 4.0", role: "AXLink", x: 0, y: 0, width: 100, height: 20), element("94 comments", role: "AXLink", x: 280, y: 23, width: 80, height: 14), element("Other", role: "AXLink", x: 0, y: 300, width: 100, height: 20), element("573 comments", role: "AXLink", x: 270, y: 300, width: 87, height: 14)]
        let index = Rust.SearchIndex(elements)
        XCTAssertEqual(index.search("helm comment"), [1])
        XCTAssertEqual(index.search("other comment"), [3])
    }

    func testMultiWordTitleFarFromTheFirstWordMatchIsFound() {
        let elements = [element("new", role: "AXLink", x: 0, y: 10, width: 30, height: 14), element("New York Times sues over AI training", role: "AXLink", x: 0, y: 400, width: 300, height: 14)]
        let index = Rust.SearchIndex(elements)
        XCTAssertEqual(index.search("new york").first, 1)
        XCTAssertEqual(index.search("new "), index.search("new"), "a trailing space searches the trimmed query")
    }

    func testSpatialNavigationThroughRust() {
        let elements = [element("Top", x: 0, y: 0, width: 50, height: 20), element("Bottom", x: 0, y: 100, width: 50, height: 20)]
        XCTAssertEqual(Rust.neighbor(of: 0, in: elements, direction: .down), 1)
        XCTAssertNil(Rust.neighbor(of: 0, in: elements, direction: .up))
        XCTAssertEqual(Rust.neighbor(of: nil, in: elements, direction: .up), 1, "without a selection, starts from a corner")
    }

    func testPlaceLabelsKeepsColumnOrder() {
        // The second label collides with the first and moves above its icon, so its position reads every column.
        // bridge.rs `place_labels_keeps_column_order` checks that any two swapped columns change it.
        let labels = [
            (anchor: CGPoint(x: 100, y: 200), iconSize: CGSize(width: 30, height: 24), labelSize: CGSize(width: 40, height: 16)),
            (anchor: CGPoint(x: 104, y: 207), iconSize: CGSize(width: 26, height: 22), labelSize: CGSize(width: 44, height: 18)),
        ]
        let positions = Rust.placeLabels(screenSize: CGSize(width: 1000, height: 1000), labels: labels)
        XCTAssertEqual(positions.map(\.point), [CGPoint(x: 80, y: 192), CGPoint(x: 82, y: 168)])
        XCTAssertEqual(positions.map(\.isDefaultPosition), [true, false])
    }
}
