import XCTest
@testable import Zaplr

final class ClickHandlerTests: XCTestCase {

    var handler: ClickHandler!

    override func setUp() {
        super.setUp()
        handler = ClickHandler()
    }

    override func tearDown() {
        handler = nil
        super.tearDown()
    }

    // MARK: - Initialization

    func testClickHandlerCanBeInstantiated() {
        let h = ClickHandler()
        XCTAssertNotNil(h)
    }

    // MARK: - setAllElements

    func testSetAllElementsWithEmptyArray() {
        handler.setAllElements([])
        // Should not crash
    }

    func testSetAllElementsWithPopulatedArray() {
        let elements = [
            makeElement(title: "Button 1", role: .button, x: 0, y: 0),
            makeElement(title: "Link 1", role: .link, x: 100, y: 100),
            makeElement(title: "Text", role: .staticText, x: 200, y: 200),
        ]

        handler.setAllElements(elements)
        // Should not crash
    }

    func testSetAllElementsCanBeCalledMultipleTimes() {
        handler.setAllElements([makeElement(title: "A", role: .button, x: 0, y: 0)])
        handler.setAllElements([makeElement(title: "B", role: .link, x: 50, y: 50)])
        handler.setAllElements([])
        // Should not crash, each call replaces previous
    }

    // MARK: - setAllElements with large data

    func testSetAllElementsWithManyElements() {
        let elements = (0..<1000).map { i in
            makeElement(
                title: "Element \(i)",
                role: .button,
                x: Double(i % 100) * 10,
                y: Double(i / 100) * 50
            )
        }

        handler.setAllElements(elements)
        // Should handle large arrays without issue
    }

    // MARK: - Helpers

    private func makeElement(title: String, role: AXRole, x: Double, y: Double) -> UIElement {
        UIElement(
            title: title,
            role: role.rawValue,
            frame: CGRect(x: x, y: y, width: 100, height: 30),
            isFromMainContent: false
        )
    }
}
