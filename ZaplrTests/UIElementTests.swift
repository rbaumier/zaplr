import XCTest
@testable import Zaplr

final class UIElementTests: XCTestCase {

    // MARK: - hasRole

    func testHasRoleReturnsTrueForMatchingRole() {
        let element = UIElement(
            title: "OK",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertTrue(element.hasRole(.button))
    }

    func testHasRoleReturnsFalseForNonMatchingRole() {
        let element = UIElement(
            title: "OK",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertFalse(element.hasRole(.link))
        XCTAssertFalse(element.hasRole(.staticText))
    }

    // MARK: - hasAnyRole

    func testHasAnyRoleReturnsTrueWhenOneMatches() {
        let element = UIElement(
            title: "Click",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertTrue(element.hasAnyRole([.button, .link]))
    }

    func testHasAnyRoleReturnsFalseWhenNoneMatch() {
        let element = UIElement(
            title: "Click",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertFalse(element.hasAnyRole([.link, .image]))
    }

    func testHasAnyRoleWithEmptyArrayReturnsFalse() {
        let element = UIElement(
            title: "X",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertFalse(element.hasAnyRole([]))
    }

    // MARK: - isStaticText

    func testIsStaticTextReturnsTrueForStaticTextRole() {
        let element = UIElement(
            title: "Hello",
            role: AXRole.staticText.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertTrue(element.isStaticText)
    }

    func testIsStaticTextReturnsFalseForOtherRole() {
        let element = UIElement(
            title: "Hello",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertFalse(element.isStaticText)
    }

    // MARK: - searchableText

    func testSearchableTextConcatenatesTitleAndRole() {
        let element = UIElement(
            title: "Submit",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertEqual(element.searchableText, "Submit AXButton")
    }

    func testSearchableTextWithEmptyTitle() {
        let element = UIElement(
            title: "",
            role: AXRole.link.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertEqual(element.searchableText, " AXLink")
    }

    // MARK: - isEditable (Rust source)

    func testIsEditableDefaultsTrueForRustSource() {
        // Rust-sourced elements have no axElement, so isEditable returns true
        let element = UIElement(
            title: "Input",
            role: AXRole.textField.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertNil(element.axElement)
        XCTAssertTrue(element.isEditable)
    }

    // MARK: - FilterMode.shouldShow

    func testFilterModeAllAlwaysShowsElement() {
        let button = UIElement(
            title: "OK",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )
        let text = UIElement(
            title: "Hello",
            role: AXRole.staticText.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertTrue(FilterMode.all.shouldShow(element: button))
        XCTAssertTrue(FilterMode.all.shouldShow(element: text))
    }

    func testFilterModeInputShowsEditableTextFields() {
        // Rust source => isEditable defaults true
        let textField = UIElement(
            title: "Name",
            role: AXRole.textField.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertTrue(FilterMode.input.shouldShow(element: textField))
    }

    func testFilterModeInputShowsEditableTextAreas() {
        let textArea = UIElement(
            title: "Comment",
            role: AXRole.textArea.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertTrue(FilterMode.input.shouldShow(element: textArea))
    }

    func testFilterModeInputShowsSearchFields() {
        let searchField = UIElement(
            title: "Search",
            role: AXRole.searchField.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertTrue(FilterMode.input.shouldShow(element: searchField))
    }

    func testFilterModeInputShowsComboBoxes() {
        let comboBox = UIElement(
            title: "Select",
            role: AXRole.comboBox.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertTrue(FilterMode.input.shouldShow(element: comboBox))
    }

    func testFilterModeInputHidesButtons() {
        let button = UIElement(
            title: "Submit",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertFalse(FilterMode.input.shouldShow(element: button))
    }

    func testFilterModeInputHidesLinks() {
        let link = UIElement(
            title: "Read more",
            role: AXRole.link.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertFalse(FilterMode.input.shouldShow(element: link))
    }

    func testFilterModeInputHidesStaticText() {
        let text = UIElement(
            title: "Label",
            role: AXRole.staticText.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertFalse(FilterMode.input.shouldShow(element: text))
    }

    // MARK: - FilterMode display names

    func testFilterModeDisplayNames() {
        XCTAssertEqual(FilterMode.all.displayName, "All Elements")
        XCTAssertEqual(FilterMode.input.displayName, "Filter: Input")
    }

    // MARK: - Source

    func testRustSourceHasNilAxElement() {
        let element = UIElement(
            title: "Test",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertNil(element.axElement)
    }

    // MARK: - Frame

    func testElementFrameIsPreserved() {
        let frame = CGRect(x: 100, y: 200, width: 300, height: 400)
        let element = UIElement(
            title: "Box",
            role: AXRole.group.rawValue,
            frame: frame,
            isFromMainContent: true
        )

        XCTAssertEqual(element.frame, frame)
        XCTAssertTrue(element.isFromMainContent)
    }

    // MARK: - Optional fields

    func testLabelFrameDefaultsToNil() {
        let element = UIElement(
            title: "Test",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertNil(element.labelFrame)
    }

    func testLabelFrameIsPreserved() {
        let labelFrame = CGRect(x: 10, y: 20, width: 80, height: 16)
        let element = UIElement(
            title: "Test",
            role: AXRole.button.rawValue,
            frame: .zero,
            labelFrame: labelFrame,
            isFromMainContent: false
        )

        XCTAssertEqual(element.labelFrame, labelFrame)
    }

    func testSearchAliasesDefaultsToEmpty() {
        let element = UIElement(
            title: "Test",
            role: AXRole.button.rawValue,
            frame: .zero,
            isFromMainContent: false
        )

        XCTAssertTrue(element.searchAliases.isEmpty)
    }

    func testSearchAliasesArePreserved() {
        let aliases = ["placeholder", "hint"]
        let element = UIElement(
            title: "Test",
            role: AXRole.textField.rawValue,
            frame: .zero,
            searchAliases: aliases,
            isFromMainContent: false
        )

        XCTAssertEqual(element.searchAliases, aliases)
    }
}
