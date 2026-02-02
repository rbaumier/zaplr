import XCTest
@testable import Zaplr

/// Tests for pure functions extracted from SearchView / ResultRow
final class SearchViewHelpersTests: XCTestCase {

    // MARK: - iconForRole tests

    /// Helper: create a minimal ResultRow to call iconForRole
    private func makeResultRow() -> ResultRow {
        let element = UIElement(
            title: "test",
            role: "AXButton",
            frame: .zero,
            isFromMainContent: false
        )
        let result = SearchResult(element: element, score: 0, matchedIndices: [])
        return ResultRow(result: result, isSelected: false, index: 0)
    }

    func testIconForRole_button() {
        let row = makeResultRow()
        XCTAssertEqual(row.iconForRole("AXButton"), "rectangle.fill")
    }

    func testIconForRole_link() {
        let row = makeResultRow()
        XCTAssertEqual(row.iconForRole("AXLink"), "link")
    }

    func testIconForRole_menuItem() {
        let row = makeResultRow()
        XCTAssertEqual(row.iconForRole("AXMenuItem"), "list.bullet")
    }

    func testIconForRole_textField() {
        let row = makeResultRow()
        XCTAssertEqual(row.iconForRole("AXTextField"), "text.cursor")
    }

    func testIconForRole_checkBox() {
        let row = makeResultRow()
        XCTAssertEqual(row.iconForRole("AXCheckBox"), "checkmark.square")
    }

    func testIconForRole_unknownFallback() {
        let row = makeResultRow()
        XCTAssertEqual(row.iconForRole("AXStaticText"), "circle.fill")
    }

    func testIconForRole_emptyString() {
        let row = makeResultRow()
        XCTAssertEqual(row.iconForRole(""), "circle.fill")
    }

    func testIconForRole_arbitraryRole() {
        let row = makeResultRow()
        XCTAssertEqual(row.iconForRole("AXSlider"), "circle.fill")
    }

    // MARK: - highlightedText documentation

    /// highlightedText() is a private instance method on ResultRow that returns a SwiftUI Text.
    /// It depends on self.result, self.isSelected, and self.result.matchedIndices.
    /// Since it returns a SwiftUI Text (opaque view), it cannot be unit-tested without
    /// snapshot testing or ViewInspector. Skipped for now.
}
