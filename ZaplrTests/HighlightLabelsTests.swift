import XCTest
@testable import Zaplr

final class HighlightLabelsTests: XCTestCase {
    func testFirstFiveElementsGetNumberedShortcuts() {
        let elements = (1...7).map { element("Item\($0)", CGFloat($0) * 100, 0, 200, 30) }
        let labels = HighlightLabels.labels(for: elements)
        XCTAssertEqual(labels.prefix(5), ["Item1 ⌘1", "Item2 ⌘2", "Item3 ⌘3", "Item4 ⌘4", "Item5 ⌘5"])
        XCTAssertEqual(labels.suffix(2), [nil, nil], "readable titles need no label")
    }

    func testElementWithoutVisibleTextNeedsLabel() {
        XCTAssertTrue(HighlightLabels.needsLabel(element("Upvote", 0, 0, 200, 30, hasVisibleText: false)))
    }

    func testScreenLocalIsIdentityOnThePrimaryScreen() {
        let rect = CGRect(x: 10, y: 20, width: 30, height: 40)
        let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)
        XCTAssertEqual(HighlightOverlay.screenLocal(rect, screenFrame: primary, primaryScreenHeight: 900), rect)
    }

    func testScreenLocalSubtractsTheScreenOrigin() {
        // A 1080-high screen right of a 900-high primary, top edges aligned: AX origin (1440, 0).
        let secondary = CGRect(x: 1440, y: -180, width: 1920, height: 1080)
        let rect = CGRect(x: 1500, y: 100, width: 30, height: 40)
        XCTAssertEqual(HighlightOverlay.screenLocal(rect, screenFrame: secondary, primaryScreenHeight: 900), CGRect(x: 60, y: 100, width: 30, height: 40))
        // A screen above the primary: AX y is negative.
        let above = CGRect(x: 0, y: 900, width: 1440, height: 900)
        XCTAssertEqual(HighlightOverlay.screenLocal(CGRect(x: 5, y: -800, width: 10, height: 10), screenFrame: above, primaryScreenHeight: 900), CGRect(x: 5, y: 100, width: 10, height: 10))
    }

    func testIconsBeyondShortcutsGetTheirTitle() {
        let elements = (1...5).map { element("B\($0)", 0, 0, 200, 30) } + [element("Settings", role: "AXImage", 0, 0, 20, 20)]
        XCTAssertEqual(HighlightLabels.labels(for: elements).last, "Settings")
    }

    func testTitleWiderThanItsElementNeedsLabel() {
        XCTAssertTrue(HighlightLabels.needsLabel(element("A very long button title", 0, 0, 20, 20)))
        XCTAssertFalse(HighlightLabels.needsLabel(element("OK", 0, 0, 200, 30)))
    }

    func testShortTitleStripsSchemeAndTruncatesToTen() {
        XCTAssertEqual(HighlightLabels.shortTitle("https://www.example.com"), "example.co")
        XCTAssertEqual(HighlightLabels.shortTitle("https://news.ycombinator.com"), "news.ycomb")
        XCTAssertEqual(HighlightLabels.shortTitle("Exactly10!"), "Exactly10!")
        XCTAssertEqual(HighlightLabels.shortTitle("Short"), "Short")
    }
}
