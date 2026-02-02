import XCTest
@testable import Zaplr

final class CoordinateConverterTests: XCTestCase {

    // MARK: - axToScreen

    func testAXToScreenConversion() {
        let result = CoordinateConverter.axToScreen(
            axPosition: CGPoint(x: 100, y: 200),
            size: CGSize(width: 50, height: 50),
            screenHeight: 1080
        )

        // y = 1080 - 200 - 50 = 830
        XCTAssertEqual(result.x, 100, accuracy: 0.001)
        XCTAssertEqual(result.y, 830, accuracy: 0.001)
    }

    func testAXToScreenAtTopOfScreen() {
        let result = CoordinateConverter.axToScreen(
            axPosition: CGPoint(x: 0, y: 0),
            size: CGSize(width: 100, height: 100),
            screenHeight: 1080
        )

        // y = 1080 - 0 - 100 = 980
        XCTAssertEqual(result.x, 0, accuracy: 0.001)
        XCTAssertEqual(result.y, 980, accuracy: 0.001)
    }

    func testAXToScreenAtBottomOfScreen() {
        let result = CoordinateConverter.axToScreen(
            axPosition: CGPoint(x: 0, y: 980),
            size: CGSize(width: 100, height: 100),
            screenHeight: 1080
        )

        // y = 1080 - 980 - 100 = 0
        XCTAssertEqual(result.x, 0, accuracy: 0.001)
        XCTAssertEqual(result.y, 0, accuracy: 0.001)
    }

    // MARK: - screenToAX

    func testScreenToAXConversion() {
        let result = CoordinateConverter.screenToAX(
            screenPosition: CGPoint(x: 100, y: 830),
            size: CGSize(width: 50, height: 50),
            screenHeight: 1080
        )

        // y = 1080 - 830 - 50 = 200
        XCTAssertEqual(result.x, 100, accuracy: 0.001)
        XCTAssertEqual(result.y, 200, accuracy: 0.001)
    }

    // MARK: - Round-trip

    func testRoundTripAXToScreenAndBack() {
        let original = CGPoint(x: 300, y: 450)
        let size = CGSize(width: 200, height: 100)
        let screenHeight: CGFloat = 1440

        let screenPos = CoordinateConverter.axToScreen(
            axPosition: original,
            size: size,
            screenHeight: screenHeight
        )
        let backToAX = CoordinateConverter.screenToAX(
            screenPosition: screenPos,
            size: size,
            screenHeight: screenHeight
        )

        XCTAssertEqual(backToAX.x, original.x, accuracy: 0.001)
        XCTAssertEqual(backToAX.y, original.y, accuracy: 0.001)
    }

    func testRoundTripScreenToAXAndBack() {
        let original = CGPoint(x: 50, y: 700)
        let size = CGSize(width: 80, height: 40)
        let screenHeight: CGFloat = 900

        let axPos = CoordinateConverter.screenToAX(
            screenPosition: original,
            size: size,
            screenHeight: screenHeight
        )
        let backToScreen = CoordinateConverter.axToScreen(
            axPosition: axPos,
            size: size,
            screenHeight: screenHeight
        )

        XCTAssertEqual(backToScreen.x, original.x, accuracy: 0.001)
        XCTAssertEqual(backToScreen.y, original.y, accuracy: 0.001)
    }

    // MARK: - Edge cases

    func testZeroScreenHeight() {
        let result = CoordinateConverter.axToScreen(
            axPosition: CGPoint(x: 10, y: 20),
            size: CGSize(width: 5, height: 5),
            screenHeight: 0
        )

        // y = 0 - 20 - 5 = -25
        XCTAssertEqual(result.x, 10, accuracy: 0.001)
        XCTAssertEqual(result.y, -25, accuracy: 0.001)
    }

    func testZeroSize() {
        let result = CoordinateConverter.axToScreen(
            axPosition: CGPoint(x: 50, y: 100),
            size: .zero,
            screenHeight: 1080
        )

        // y = 1080 - 100 - 0 = 980
        XCTAssertEqual(result.x, 50, accuracy: 0.001)
        XCTAssertEqual(result.y, 980, accuracy: 0.001)
    }

    func testXIsPreserved() {
        let result = CoordinateConverter.axToScreen(
            axPosition: CGPoint(x: 999, y: 0),
            size: CGSize(width: 10, height: 10),
            screenHeight: 500
        )

        XCTAssertEqual(result.x, 999, accuracy: 0.001)
    }
}
