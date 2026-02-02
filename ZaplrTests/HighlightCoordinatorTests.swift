import XCTest
@testable import Zaplr

/// Unit tests for HighlightCoordinator pure logic:
/// - shouldShowLabel(for:) role-based decisions
/// - createHighlights() color/label/selection styling
/// - Label numbering with shortcutStartIndex
/// - Title truncation and URL stripping
final class HighlightCoordinatorTests: XCTestCase {

    var coordinator: HighlightCoordinator!

    override func setUp() {
        super.setUp()
        coordinator = HighlightCoordinator()
    }

    override func tearDown() {
        coordinator = nil
        super.tearDown()
    }

    // MARK: - Helper: Create UIElement (Rust source, no AX)

    private func makeElement(
        title: String = "Test",
        role: AXRole = .button,
        frame: CGRect = CGRect(x: 0, y: 0, width: 100, height: 40),
        isFromMainContent: Bool = false
    ) -> UIElement {
        UIElement(
            title: title,
            role: role.rawValue,
            frame: frame,
            isFromMainContent: isFromMainContent
        )
    }

    private func makeResult(
        title: String = "Test",
        role: AXRole = .button,
        frame: CGRect = CGRect(x: 0, y: 0, width: 100, height: 40),
        score: Int = 100,
        matchedIndices: [Int] = []
    ) -> SearchResult {
        let element = makeElement(title: title, role: role, frame: frame)
        return SearchResult(element: element, score: score, matchedIndices: matchedIndices)
    }

    // MARK: - shouldShowLabel Tests

    func testShouldShowLabel_staticText_returnsFalse() {
        let element = makeElement(role: .staticText)
        XCTAssertFalse(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_image_returnsTrue() {
        let element = makeElement(role: .image)
        XCTAssertTrue(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_graphic_returnsTrue() {
        let element = makeElement(role: .graphic)
        XCTAssertTrue(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_button_noAXChildren_returnsTrue() {
        // Rust-source element has no axElement, so hasStaticTextChild() returns false
        let element = makeElement(role: .button)
        XCTAssertTrue(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_link_noAXChildren_returnsTrue() {
        let element = makeElement(role: .link)
        XCTAssertTrue(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_checkBox_noAXChildren_returnsTrue() {
        let element = makeElement(role: .checkBox)
        XCTAssertTrue(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_popUpButton_noAXChildren_returnsTrue() {
        let element = makeElement(role: .popUpButton)
        XCTAssertTrue(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_menuItem_noAXChildren_returnsTrue() {
        let element = makeElement(role: .menuItem)
        XCTAssertTrue(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_group_returnsFalse() {
        let element = makeElement(role: .group)
        XCTAssertFalse(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_textField_returnsFalse() {
        let element = makeElement(role: .textField)
        XCTAssertFalse(coordinator.shouldShowLabel(for: element))
    }

    func testShouldShowLabel_heading_returnsFalse() {
        let element = makeElement(role: .heading)
        XCTAssertFalse(coordinator.shouldShowLabel(for: element))
    }

    // MARK: - createHighlights: Empty / Single

    func testCreateHighlights_emptyResults_returnsEmpty() {
        let highlights = coordinator.createHighlights(results: [], selectedIndex: 0)
        XCTAssertTrue(highlights.isEmpty)
    }

    func testCreateHighlights_singleButton_selected() {
        let results = [makeResult(title: "Submit", role: .button)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        XCTAssertEqual(highlights.count, 1)
        let h = highlights[0]

        // Selected → green style
        let style = HighlightRenderer.styleForSelection(isSelected: true)
        XCTAssertEqual(h.red, style.red)
        XCTAssertEqual(h.green, style.green)
        XCTAssertEqual(h.blue, style.blue)
        XCTAssertEqual(h.alpha, 1.0)
        XCTAssertFalse(h.isStaticText)
    }

    // MARK: - createHighlights: Static text handling

    func testCreateHighlights_staticText_invisibleUnlessSelected() {
        let results = [
            makeResult(title: "Hello", role: .staticText),
            makeResult(title: "Click me", role: .button),
        ]

        // Index 1 selected (button)
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 1)
        XCTAssertEqual(highlights.count, 2)

        // Static text not selected → alpha 0
        XCTAssertEqual(highlights[0].alpha, 0.0)
        XCTAssertTrue(highlights[0].isStaticText)
        XCTAssertNil(highlights[0].label)

        // Button selected → alpha 1
        XCTAssertEqual(highlights[1].alpha, 1.0)
        XCTAssertFalse(highlights[1].isStaticText)
    }

    func testCreateHighlights_staticText_selectedBecomesVisible() {
        let results = [makeResult(title: "Hello", role: .staticText)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        XCTAssertEqual(highlights[0].alpha, 1.0)
        XCTAssertTrue(highlights[0].isStaticText)
    }

    // MARK: - createHighlights: Label numbering (shortcut ⌘1-5)

    func testCreateHighlights_firstFiveLabeled_getShortcuts() {
        // 6 buttons → first 5 get ⌘1..⌘5, 6th gets just title
        let results = (1...6).map { i in
            makeResult(title: "B\(i)", role: .button, frame: CGRect(x: Double(i) * 110, y: 0, width: 100, height: 40))
        }

        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)
        XCTAssertEqual(highlights.count, 6)

        XCTAssertEqual(highlights[0].label, "B1 ⌘1")
        XCTAssertEqual(highlights[1].label, "B2 ⌘2")
        XCTAssertEqual(highlights[2].label, "B3 ⌘3")
        XCTAssertEqual(highlights[3].label, "B4 ⌘4")
        XCTAssertEqual(highlights[4].label, "B5 ⌘5")
        XCTAssertEqual(highlights[5].label, "B6")
    }

    func testCreateHighlights_staticTextDoesNotConsumeShortcutSlot() {
        // Static text between buttons should not eat a shortcut number
        let results = [
            makeResult(title: "Btn1", role: .button),
            makeResult(title: "Text", role: .staticText),
            makeResult(title: "Btn2", role: .button, frame: CGRect(x: 200, y: 0, width: 100, height: 40)),
        ]

        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        XCTAssertEqual(highlights[0].label, "Btn1 ⌘1")
        XCTAssertNil(highlights[1].label)  // static text
        XCTAssertEqual(highlights[2].label, "Btn2 ⌘2")
    }

    func testCreateHighlights_groupDoesNotGetLabel() {
        let results = [
            makeResult(title: "Grp", role: .group),
            makeResult(title: "Btn", role: .button, frame: CGRect(x: 200, y: 0, width: 100, height: 40)),
        ]

        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        XCTAssertNil(highlights[0].label)  // group → no label
        XCTAssertEqual(highlights[1].label, "Btn ⌘1")  // still ⌘1 (group didn't consume)
    }

    // MARK: - createHighlights: Title truncation

    func testCreateHighlights_longTitle_truncatedTo10Chars() {
        let results = [makeResult(title: "VeryLongButtonTitle", role: .button)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        // "VeryLongBu" (10 chars) + " ⌘1"
        XCTAssertEqual(highlights[0].label, "VeryLongBu ⌘1")
    }

    func testCreateHighlights_exactlyTenChars_noTruncation() {
        let results = [makeResult(title: "1234567890", role: .button)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)
        XCTAssertEqual(highlights[0].label, "1234567890 ⌘1")
    }

    func testCreateHighlights_shortTitle_noTruncation() {
        let results = [makeResult(title: "OK", role: .button)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)
        XCTAssertEqual(highlights[0].label, "OK ⌘1")
    }

    // MARK: - createHighlights: URL prefix stripping

    func testCreateHighlights_httpsWwwPrefix_stripped() {
        let results = [makeResult(title: "https://www.example.com/page", role: .link)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        // "example.co" (10 chars truncated from "example.com/page") + " ⌘1"
        XCTAssertEqual(highlights[0].label, "example.co ⌘1")
    }

    func testCreateHighlights_httpsPrefix_stripped() {
        let results = [makeResult(title: "https://api.test.io", role: .link)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        // "api.test.i" (10 chars from "api.test.io") + " ⌘1"
        XCTAssertEqual(highlights[0].label, "api.test.i ⌘1")
    }

    func testCreateHighlights_noHttpsPrefix_unchanged() {
        let results = [makeResult(title: "Click here", role: .link)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)
        XCTAssertEqual(highlights[0].label, "Click here ⌘1")
    }

    // MARK: - createHighlights: Selection styling

    func testCreateHighlights_selectedUsesGreenStyle() {
        let results = [
            makeResult(title: "A", role: .button),
            makeResult(title: "B", role: .button, frame: CGRect(x: 200, y: 0, width: 100, height: 40)),
        ]

        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        let selectedStyle = HighlightRenderer.styleForSelection(isSelected: true)
        let unselectedStyle = HighlightRenderer.styleForSelection(isSelected: false)

        // Index 0 selected → green
        XCTAssertEqual(highlights[0].red, selectedStyle.red)
        XCTAssertEqual(highlights[0].green, selectedStyle.green)
        XCTAssertEqual(highlights[0].blue, selectedStyle.blue)

        // Index 1 not selected → yellow
        XCTAssertEqual(highlights[1].red, unselectedStyle.red)
        XCTAssertEqual(highlights[1].green, unselectedStyle.green)
        XCTAssertEqual(highlights[1].blue, unselectedStyle.blue)
    }

    func testCreateHighlights_selectedStaticTextUsesGreenStyle() {
        let results = [makeResult(title: "Text", role: .staticText)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        let style = HighlightRenderer.styleForSelection(isSelected: true, isStaticText: true)
        XCTAssertEqual(highlights[0].red, style.red)
        XCTAssertEqual(highlights[0].green, style.green)
    }

    // MARK: - createHighlights: Edge cases

    func testCreateHighlights_selectedIndexOutOfBounds_noGreenHighlight() {
        let results = [makeResult(title: "Only", role: .button)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 5)

        // No highlight should have selected (green) style
        let selectedStyle = HighlightRenderer.styleForSelection(isSelected: true)
        for h in highlights {
            XCTAssertNotEqual(h.red, selectedStyle.red)
        }
    }

    func testCreateHighlights_negativeSelectedIndex_noGreenHighlight() {
        let results = [makeResult(title: "Only", role: .button)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: -1)

        let selectedStyle = HighlightRenderer.styleForSelection(isSelected: true)
        for h in highlights {
            XCTAssertNotEqual(h.red, selectedStyle.red)
        }
    }

    func testCreateHighlights_allNonLabeledRoles_noShortcutsConsumed() {
        // All elements that don't get labels should not consume shortcut slots
        let results = [
            makeResult(title: "A", role: .staticText),
            makeResult(title: "B", role: .group, frame: CGRect(x: 110, y: 0, width: 100, height: 40)),
            makeResult(title: "C", role: .textField, frame: CGRect(x: 220, y: 0, width: 100, height: 40)),
            makeResult(title: "D", role: .button, frame: CGRect(x: 330, y: 0, width: 100, height: 40)),
        ]

        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        // Only the button (index 3) gets a label, and it should be ⌘1
        XCTAssertNil(highlights[0].label)
        XCTAssertNil(highlights[1].label)
        XCTAssertNil(highlights[2].label)
        XCTAssertEqual(highlights[3].label, "D ⌘1")
    }

    func testCreateHighlights_preservesFrames() {
        let frame = CGRect(x: 50, y: 100, width: 200, height: 30)
        let results = [makeResult(title: "X", role: .button, frame: frame)]
        let highlights = coordinator.createHighlights(results: results, selectedIndex: 0)

        XCTAssertEqual(highlights[0].frame, frame)
    }

    func testCreateHighlights_nonStaticAlpha_alwaysOne() {
        let results = [
            makeResult(title: "A", role: .button),
            makeResult(title: "B", role: .link, frame: CGRect(x: 200, y: 0, width: 100, height: 40)),
            makeResult(title: "C", role: .image, frame: CGRect(x: 400, y: 0, width: 100, height: 40)),
        ]

        let highlights = coordinator.createHighlights(results: results, selectedIndex: 1)

        // All non-static-text elements have alpha 1.0 regardless of selection
        for h in highlights {
            XCTAssertEqual(h.alpha, 1.0)
        }
    }

    // MARK: - styleForSelection sanity checks

    func testStyleForSelection_selected_isGreen() {
        let style = HighlightRenderer.styleForSelection(isSelected: true)
        XCTAssertEqual(style.red, 0.0)
        XCTAssertGreaterThan(style.green, 0.7)
    }

    func testStyleForSelection_unselected_isYellow() {
        let style = HighlightRenderer.styleForSelection(isSelected: false)
        XCTAssertGreaterThan(style.red, 0.9)
        XCTAssertGreaterThan(style.green, 0.6)
        XCTAssertEqual(style.blue, 0.0)
    }

    func testStyleForSelection_staticTextUnselected_isBlue() {
        let style = HighlightRenderer.styleForSelection(isSelected: false, isStaticText: true)
        XCTAssertEqual(style.red, 0.0)
        XCTAssertGreaterThan(style.blue, 0.9)
        XCTAssertEqual(style.fillAlpha, 0.0)
    }
}
