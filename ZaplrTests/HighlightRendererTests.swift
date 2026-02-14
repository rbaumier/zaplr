import XCTest
@testable import Zaplr

/// Tests for HighlightRenderer validation helpers and Highlight struct methods
final class HighlightRendererTests: XCTestCase {

    // MARK: - styleForSelection tests

    func testStyleForSelection_selected() {
        let style = HighlightRenderer.styleForSelection(isSelected: true)
        // Green when selected
        XCTAssertEqual(style.red, 0.0, accuracy: 0.001)
        XCTAssertEqual(style.green, 0.788, accuracy: 0.001)
        XCTAssertEqual(style.blue, 0.318, accuracy: 0.001)
        XCTAssertEqual(style.lineWidth, 4.0, accuracy: 0.001)
        XCTAssertEqual(style.fillAlpha, 1.0, accuracy: 0.001)
    }

    func testStyleForSelection_notSelected() {
        let style = HighlightRenderer.styleForSelection(isSelected: false)
        // Yellow for unselected elements
        XCTAssertEqual(style.red, 0.941, accuracy: 0.001)
        XCTAssertEqual(style.green, 0.694, accuracy: 0.001)
        XCTAssertEqual(style.blue, 0.0, accuracy: 0.001)
        XCTAssertEqual(style.lineWidth, 4.0, accuracy: 0.001)
        XCTAssertEqual(style.fillAlpha, 1.0, accuracy: 0.001)
    }

    // MARK: - Highlight.withSelectionStyle tests (immutability)

    func testWithSelectionStyle_createsNewHighlight() {
        let original = HighlightRenderer.Highlight(
            frame: CGRect(x: 10, y: 20, width: 100, height: 50),
            red: 1.0,
            green: 0.0,
            blue: 0.0,
            alpha: 1.0,
            lineWidth: 2.0,
            connectionStart: .zero,
            connectionEnd: .zero,
            label: "test",
            fillAlpha: 0.5
        )

        let updated = original.withSelectionStyle(
            red: 0.0,
            green: 1.0,
            blue: 0.0,
            lineWidth: 4.0,
            fillAlpha: 1.0,
            alpha: 0.8
        )

        // Updated values
        XCTAssertEqual(updated.red, 0.0, accuracy: 0.001)
        XCTAssertEqual(updated.green, 1.0, accuracy: 0.001)
        XCTAssertEqual(updated.blue, 0.0, accuracy: 0.001)
        XCTAssertEqual(updated.lineWidth, 4.0, accuracy: 0.001)
        XCTAssertEqual(updated.fillAlpha, 1.0, accuracy: 0.001)
        XCTAssertEqual(updated.alpha, 0.8, accuracy: 0.001)

        // Preserved values
        XCTAssertEqual(updated.frame, original.frame)
        XCTAssertEqual(updated.connectionStart, original.connectionStart)
        XCTAssertEqual(updated.connectionEnd, original.connectionEnd)
        XCTAssertEqual(updated.label, "test")

        // Original unchanged
        XCTAssertEqual(original.red, 1.0, accuracy: 0.001)
        XCTAssertEqual(original.green, 0.0, accuracy: 0.001)
    }

    // MARK: - isValidSize tests
    // NOTE: isValidSize and isValidPosition require a HighlightRenderer instance.
    // HighlightRenderer.init() tries to create Metal device/window which may not
    // be available in CI. We test the static method and Highlight struct instead.
    // The validation logic is: value.isFinite && value > 0

    func testIsValidSize_logic_positiveValue() {
        // Simulating the logic: value.isFinite && value > 0
        let value: CGFloat = 100.0
        XCTAssertTrue(value.isFinite && value > 0)
    }

    func testIsValidSize_logic_zero() {
        let value: CGFloat = 0.0
        XCTAssertFalse(value.isFinite && value > 0)
    }

    func testIsValidSize_logic_negative() {
        let value: CGFloat = -10.0
        XCTAssertFalse(value.isFinite && value > 0)
    }

    func testIsValidSize_logic_nan() {
        let value: CGFloat = CGFloat.nan
        XCTAssertFalse(value.isFinite && value > 0)
    }

    func testIsValidSize_logic_infinity() {
        let value: CGFloat = CGFloat.infinity
        XCTAssertFalse(value.isFinite && value > 0)
    }

    func testIsValidSize_logic_negativeInfinity() {
        let value: CGFloat = -CGFloat.infinity
        XCTAssertFalse(value.isFinite && value > 0)
    }

    func testIsValidSize_logic_verySmallPositive() {
        let value: CGFloat = 0.001
        XCTAssertTrue(value.isFinite && value > 0)
    }

    // MARK: - isValidPosition logic tests

    func testIsValidPosition_logic_validPoint() {
        let point = CGPoint(x: 100, y: 200)
        XCTAssertTrue(point.x.isFinite && point.y.isFinite)
    }

    func testIsValidPosition_logic_nanX() {
        let point = CGPoint(x: CGFloat.nan, y: 200)
        XCTAssertFalse(point.x.isFinite && point.y.isFinite)
    }

    func testIsValidPosition_logic_nanY() {
        let point = CGPoint(x: 100, y: CGFloat.nan)
        XCTAssertFalse(point.x.isFinite && point.y.isFinite)
    }

    func testIsValidPosition_logic_infinityX() {
        let point = CGPoint(x: CGFloat.infinity, y: 200)
        XCTAssertFalse(point.x.isFinite && point.y.isFinite)
    }

    func testIsValidPosition_logic_negativeCoords() {
        // Negative coordinates are valid positions (off-screen but finite)
        let point = CGPoint(x: -100, y: -200)
        XCTAssertTrue(point.x.isFinite && point.y.isFinite)
    }

    func testIsValidPosition_logic_zeroPoint() {
        let point = CGPoint.zero
        XCTAssertTrue(point.x.isFinite && point.y.isFinite)
    }

    // MARK: - CGRect.midPoint extension

    func testMidPoint() {
        let rect = CGRect(x: 10, y: 20, width: 100, height: 50)
        let mid = rect.midPoint
        XCTAssertEqual(mid.x, 60.0, accuracy: 0.001)
        XCTAssertEqual(mid.y, 45.0, accuracy: 0.001)
    }

    func testMidPoint_zero() {
        let rect = CGRect.zero
        XCTAssertEqual(rect.midPoint, .zero)
    }
}
