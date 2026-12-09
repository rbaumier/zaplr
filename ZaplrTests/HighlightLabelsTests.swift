import XCTest
@testable import Zaplr

final class HighlightLabelsTests: XCTestCase {
    func testFirstFiveElementsGetNumberedShortcuts() {
        let elements = (1...7).map { element("Item\($0)", x: CGFloat($0) * 100, y: 0, width: 200, height: 30) }
        let labels = HighlightLabels.labels(for: elements)
        XCTAssertEqual(labels.prefix(5), ["Item1 ⌘1", "Item2 ⌘2", "Item3 ⌘3", "Item4 ⌘4", "Item5 ⌘5"])
        XCTAssertEqual(labels.suffix(2), [nil, nil], "readable titles need no label")
    }

    func testShortcutKeysAreTheDigitRowOneToFive() {
        XCTAssertEqual(HighlightLabels.shortcutKeyCodes, [18, 19, 20, 21, 23])
    }

    func testElementWithoutVisibleTextNeedsLabel() {
        XCTAssertTrue(HighlightLabels.needsLabel(element("Upvote", x: 0, y: 0, width: 200, height: 30, hasVisibleText: false)))
    }

    func testIconsBeyondShortcutsGetTheirTitle() {
        let elements = (1...5).map { element("B\($0)", x: 0, y: 0, width: 200, height: 30) } + [element("Settings", role: "AXImage", x: 0, y: 0, width: 20, height: 20)]
        XCTAssertEqual(HighlightLabels.labels(for: elements).last, "Settings")
    }

    func testTitleWiderThanItsElementNeedsLabel() {
        XCTAssertTrue(HighlightLabels.needsLabel(element("A very long button title", x: 0, y: 0, width: 20, height: 20)))
        XCTAssertFalse(HighlightLabels.needsLabel(element("OK", x: 0, y: 0, width: 200, height: 30)))
    }

    func testShortTitleStripsSchemeAndTruncatesToTen() {
        XCTAssertEqual(HighlightLabels.shortTitle("https://www.example.com"), "example.co")
        XCTAssertEqual(HighlightLabels.shortTitle("https://news.ycombinator.com"), "news.ycomb")
        XCTAssertEqual(HighlightLabels.shortTitle("Exactly10!"), "Exactly10!")
        XCTAssertEqual(HighlightLabels.shortTitle("Short"), "Short")
    }
}
