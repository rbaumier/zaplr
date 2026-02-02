import XCTest
@testable import Zaplr

/// Unit tests for ClickHandler.findSafeClickPoint geometry logic
/// Uses Rust-extracted UIElements (no AXUIElement) for testability
final class ClickHandlerGeometryTests: XCTestCase {

    var clickHandler: ClickHandler!

    override func setUp() {
        super.setUp()
        clickHandler = ClickHandler()
    }

    override func tearDown() {
        clickHandler = nil
        super.tearDown()
    }

    // MARK: - No Overlapping Elements

    func testNoOverlaps_ReturnsCenterOfFrame() {
        let target = makeElement(title: "Button", x: 100, y: 100, w: 200, h: 50)

        clickHandler.setAllElements([target])

        let point = clickHandler.findSafeClickPoint(for: target)

        XCTAssertEqual(point.x, 200, accuracy: 0.01, "Should return midX")
        XCTAssertEqual(point.y, 125, accuracy: 0.01, "Should return midY")
    }

    func testNoOverlaps_MultipleNonIntersectingElements() {
        let target = makeElement(title: "Target", x: 100, y: 100, w: 200, h: 50)
        let other = makeElement(title: "Other", x: 500, y: 500, w: 100, h: 30)

        clickHandler.setAllElements([target, other])

        let point = clickHandler.findSafeClickPoint(for: target)

        XCTAssertEqual(point.x, 200, accuracy: 0.01)
        XCTAssertEqual(point.y, 125, accuracy: 0.01)
    }

    // MARK: - Single Overlapping Element

    func testSingleOverlap_CoveringCenter_ReturnsAlternativePoint() {
        // Target: 100,100 -> 300,150 (center = 200, 125)
        let target = makeElement(title: "Target", x: 100, y: 100, w: 200, h: 50)

        // Overlap covers the center region but not the left edge
        // Overlap: 150,90 -> 350,160 (covers center of target)
        let overlap = makeElement(title: "Overlap", x: 150, y: 90, w: 200, h: 70)

        clickHandler.setAllElements([target, overlap])

        let point = clickHandler.findSafeClickPoint(for: target)

        // Center (200,125) is inside overlap. The algorithm tries test points:
        // Left edge: (105, 125) - NOT in overlap (150..350), should be chosen
        XCTAssertEqual(point.x, 105, accuracy: 0.01, "Should pick left edge point")
        XCTAssertEqual(point.y, 125, accuracy: 0.01, "Should pick vertical center")
    }

    func testSingleOverlap_CoveringLeftSide_ReturnsRightOrTopPoint() {
        // Target: 100,100 -> 300,150
        let target = makeElement(title: "Target", x: 100, y: 100, w: 200, h: 50)

        // Overlap covers the left side including left edge test points
        // Overlap: 50,50 -> 210,200 (covers left half + center of target)
        let overlap = makeElement(title: "Overlap", x: 50, y: 50, w: 160, h: 150)

        clickHandler.setAllElements([target, overlap])

        let point = clickHandler.findSafeClickPoint(for: target)

        // Left edge (105,125): x=105 is inside overlap (50..210) -> skip
        // Top-left (105,105): x=105 is inside overlap -> skip
        // Bottom-left (105,145): x=105 is inside overlap -> skip
        // Top edge (200,105): x=200 is NOT inside overlap (50..210) -> x=200 >= 210? No, 200 < 210 -> skip
        // Right edge (295,125): x=295 is NOT inside overlap -> should be chosen
        XCTAssertEqual(point.x, 295, accuracy: 0.01)
        XCTAssertEqual(point.y, 125, accuracy: 0.01)
    }

    // MARK: - Multiple Overlapping Elements

    func testMultipleOverlaps_FindsNonOverlappingPoint() {
        // Target: 100,100 -> 400,200
        let target = makeElement(title: "Target", x: 100, y: 100, w: 300, h: 100)

        // Overlap1 covers left portion: 50,80 -> 200,220
        let overlap1 = makeElement(title: "Overlap1", x: 50, y: 80, w: 150, h: 140)

        // Overlap2 covers right portion: 300,80 -> 450,220
        let overlap2 = makeElement(title: "Overlap2", x: 300, y: 80, w: 150, h: 140)

        clickHandler.setAllElements([target, overlap1, overlap2])

        let point = clickHandler.findSafeClickPoint(for: target)

        // Center (250,150) is between overlaps, not inside either
        // overlap1: 50..200, overlap2: 300..450 -> 250 is safe
        // But first test point is left edge (105,150) which IS in overlap1
        // top-left (105,105) IS in overlap1
        // bottom-left (105,195) IS in overlap1
        // top edge (250,105): x=250 not in overlap1(50..200), not in overlap2(300..450) -> SAFE
        XCTAssertEqual(point.x, 250, accuracy: 0.01, "Should find safe point at top edge")
        XCTAssertEqual(point.y, 105, accuracy: 0.01)
    }

    func testMultipleOverlaps_AllTestPointsCovered_FallsBackToCenter() {
        // Target: 100,100 -> 120,110 (very small: 20x10)
        let target = makeElement(title: "Tiny", x: 100, y: 100, w: 20, h: 10)

        // Huge overlap covers everything
        let overlap = makeElement(title: "BigOverlap", x: 0, y: 0, w: 500, h: 500)

        clickHandler.setAllElements([target, overlap])

        let point = clickHandler.findSafeClickPoint(for: target)

        // All test points will be inside the big overlap, so fallback to center
        XCTAssertEqual(point.x, 110, accuracy: 0.01, "Should fallback to center midX")
        XCTAssertEqual(point.y, 105, accuracy: 0.01, "Should fallback to center midY")
    }

    // MARK: - Tiny Element (smaller than 2*padding)

    func testTinyElement_SmallerThanDoublePadding_StillReturnsPoint() {
        // Element smaller than 2*5=10 in both dimensions
        let target = makeElement(title: "Tiny", x: 100, y: 100, w: 6, h: 6)

        clickHandler.setAllElements([target])

        let point = clickHandler.findSafeClickPoint(for: target)

        // No overlaps -> returns center
        XCTAssertEqual(point.x, 103, accuracy: 0.01)
        XCTAssertEqual(point.y, 103, accuracy: 0.01)
    }

    func testTinyElement_WithOverlap_TestPointsOutsideFrame_FallsBackToCenter() {
        // 4x4 element, padding=5 means test points will be outside the frame
        let target = makeElement(title: "Micro", x: 100, y: 100, w: 4, h: 4)

        // Partial overlap
        let overlap = makeElement(title: "Overlap", x: 101, y: 101, w: 10, h: 10)

        clickHandler.setAllElements([target, overlap])

        let point = clickHandler.findSafeClickPoint(for: target)

        // Test points with padding=5 would be:
        // Left edge: (105, 102) - outside frame (100..104)
        // All test points will be outside the 4x4 frame
        // Falls back to center: (102, 102)
        XCTAssertEqual(point.x, 102, accuracy: 0.01)
        XCTAssertEqual(point.y, 102, accuracy: 0.01)
    }

    // MARK: - Zero Rect Edge Case

    func testZeroRectElement_ReturnsOriginAsCenter() {
        let target = makeElement(title: "Zero", x: 50, y: 50, w: 0, h: 0)

        clickHandler.setAllElements([target])

        let point = clickHandler.findSafeClickPoint(for: target)

        // CGRect(50,50,0,0).midX = 50, midY = 50
        XCTAssertEqual(point.x, 50, accuracy: 0.01)
        XCTAssertEqual(point.y, 50, accuracy: 0.01)
    }

    func testZeroRectElement_WithOverlap_FallsBackToCenter() {
        let target = makeElement(title: "Zero", x: 50, y: 50, w: 0, h: 0)
        let overlap = makeElement(title: "Overlap", x: 40, y: 40, w: 30, h: 30)

        clickHandler.setAllElements([target, overlap])

        let point = clickHandler.findSafeClickPoint(for: target)

        // Zero-size rect: no test points can be "contained" in it
        // Falls back to center (50, 50)
        XCTAssertEqual(point.x, 50, accuracy: 0.01)
        XCTAssertEqual(point.y, 50, accuracy: 0.01)
    }

    // MARK: - Self-Exclusion with Rust Elements

    func testSelfExclusion_RustElements_UsesFrameAndTitleFallback() {
        // Two elements with same frame and title should be treated as "self"
        let target = makeElement(title: "SameButton", x: 100, y: 100, w: 200, h: 50)
        let duplicate = makeElement(title: "SameButton", x: 100, y: 100, w: 200, h: 50)

        clickHandler.setAllElements([target, duplicate])

        let point = clickHandler.findSafeClickPoint(for: target)

        // Duplicate has same frame+title, so it's filtered as "self"
        // No real overlaps -> center
        XCTAssertEqual(point.x, 200, accuracy: 0.01)
        XCTAssertEqual(point.y, 125, accuracy: 0.01)
    }

    func testSelfExclusion_DifferentTitle_NotFilteredAsSelf() {
        let target = makeElement(title: "Button A", x: 100, y: 100, w: 200, h: 50)
        let other = makeElement(title: "Button B", x: 100, y: 100, w: 200, h: 50)

        clickHandler.setAllElements([target, other])

        let point = clickHandler.findSafeClickPoint(for: target)

        // Same frame but different title -> NOT filtered as self
        // Other fully covers target, all test points are in overlap -> fallback to center
        XCTAssertEqual(point.x, 200, accuracy: 0.01)
        XCTAssertEqual(point.y, 125, accuracy: 0.01)
    }

    // MARK: - Helpers

    private func makeElement(
        title: String,
        x: CGFloat,
        y: CGFloat,
        w: CGFloat,
        h: CGFloat
    ) -> UIElement {
        return UIElement(
            title: title,
            role: "AXButton",
            frame: CGRect(x: x, y: y, width: w, height: h),
            isFromMainContent: false
        )
    }
}
