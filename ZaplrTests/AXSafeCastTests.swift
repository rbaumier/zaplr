import XCTest
import ApplicationServices
@testable import Zaplr

final class AXSafeCastTests: XCTestCase {

    // MARK: - Nil inputs

    func testToAXElementWithNilReturnsNil() {
        XCTAssertNil(AXSafeCast.toAXElement(nil))
    }

    func testToCGPointWithNilReturnsNil() {
        XCTAssertNil(AXSafeCast.toCGPoint(nil))
    }

    func testToCGSizeWithNilReturnsNil() {
        XCTAssertNil(AXSafeCast.toCGSize(nil))
    }

    func testToCGRectWithNilReturnsNil() {
        XCTAssertNil(AXSafeCast.toCGRect(nil))
    }

    // MARK: - Invalid type inputs

    func testToAXElementWithStringReturnsNil() {
        let value: AnyObject = NSString(string: "not an element")
        XCTAssertNil(AXSafeCast.toAXElement(value))
    }

    func testToCGPointWithStringReturnsNil() {
        let value: AnyObject = NSString(string: "not a point")
        XCTAssertNil(AXSafeCast.toCGPoint(value))
    }

    func testToCGSizeWithStringReturnsNil() {
        let value: AnyObject = NSString(string: "not a size")
        XCTAssertNil(AXSafeCast.toCGSize(value))
    }

    func testToCGRectWithStringReturnsNil() {
        let value: AnyObject = NSNumber(value: 42)
        XCTAssertNil(AXSafeCast.toCGRect(value))
    }

    // MARK: - Boolean checks with nil

    func testIsAXValueWithNilReturnsFalse() {
        XCTAssertFalse(AXSafeCast.isAXValue(nil))
    }

    func testIsAXElementWithNilReturnsFalse() {
        XCTAssertFalse(AXSafeCast.isAXElement(nil))
    }

    // MARK: - Boolean checks with wrong types

    func testIsAXValueWithStringReturnsFalse() {
        let value: AnyObject = NSString(string: "test")
        XCTAssertFalse(AXSafeCast.isAXValue(value))
    }

    func testIsAXElementWithStringReturnsFalse() {
        let value: AnyObject = NSString(string: "test")
        XCTAssertFalse(AXSafeCast.isAXElement(value))
    }

    // MARK: - Valid AXValue extraction

    func testToCGPointWithValidAXValue() {
        var point = CGPoint(x: 10, y: 20)
        guard let axValue = AXValueCreate(.cgPoint, &point) else {
            XCTFail("Failed to create AXValue for CGPoint")
            return
        }

        guard let result = AXSafeCast.toCGPoint(axValue as AnyObject) else {
            XCTFail("Expected non-nil CGPoint")
            return
        }

        XCTAssertEqual(result.x, 10, accuracy: 0.001)
        XCTAssertEqual(result.y, 20, accuracy: 0.001)
    }

    func testToCGSizeWithValidAXValue() {
        var size = CGSize(width: 300, height: 400)
        guard let axValue = AXValueCreate(.cgSize, &size) else {
            XCTFail("Failed to create AXValue for CGSize")
            return
        }

        guard let result = AXSafeCast.toCGSize(axValue as AnyObject) else {
            XCTFail("Expected non-nil CGSize")
            return
        }

        XCTAssertEqual(result.width, 300, accuracy: 0.001)
        XCTAssertEqual(result.height, 400, accuracy: 0.001)
    }

    func testToCGRectWithValidAXValue() {
        var rect = CGRect(x: 10, y: 20, width: 300, height: 400)
        guard let axValue = AXValueCreate(.cgRect, &rect) else {
            XCTFail("Failed to create AXValue for CGRect")
            return
        }

        guard let result = AXSafeCast.toCGRect(axValue as AnyObject) else {
            XCTFail("Expected non-nil CGRect")
            return
        }

        XCTAssertEqual(result.origin.x, 10, accuracy: 0.001)
        XCTAssertEqual(result.origin.y, 20, accuracy: 0.001)
        XCTAssertEqual(result.size.width, 300, accuracy: 0.001)
        XCTAssertEqual(result.size.height, 400, accuracy: 0.001)
    }

    // MARK: - AXValue type mismatch

    func testToCGPointWithSizeAXValueReturnsNil() {
        // Create an AXValue of type cgSize, then try to extract as cgPoint
        var size = CGSize(width: 100, height: 200)
        guard let axValue = AXValueCreate(.cgSize, &size) else {
            XCTFail("Failed to create AXValue for CGSize")
            return
        }

        // isAXValue should be true (it is an AXValue)
        XCTAssertTrue(AXSafeCast.isAXValue(axValue as AnyObject))

        // But extracting as CGPoint should fail (wrong sub-type)
        let result = AXSafeCast.toCGPoint(axValue as AnyObject)
        XCTAssertNil(result)
    }

    func testToCGSizeWithPointAXValueReturnsNil() {
        var point = CGPoint(x: 50, y: 60)
        guard let axValue = AXValueCreate(.cgPoint, &point) else {
            XCTFail("Failed to create AXValue for CGPoint")
            return
        }

        let result = AXSafeCast.toCGSize(axValue as AnyObject)
        XCTAssertNil(result)
    }

    // MARK: - isAXValue with valid AXValue

    func testIsAXValueWithValidAXValueReturnsTrue() {
        var point = CGPoint(x: 0, y: 0)
        guard let axValue = AXValueCreate(.cgPoint, &point) else {
            XCTFail("Failed to create AXValue")
            return
        }

        XCTAssertTrue(AXSafeCast.isAXValue(axValue as AnyObject))
    }

    // MARK: - isAXElement with valid AXUIElement

    func testIsAXElementWithValidElementReturnsTrue() {
        // Create a system-wide AXUIElement (no accessibility permissions needed)
        let systemWide = AXUIElementCreateSystemWide()
        XCTAssertTrue(AXSafeCast.isAXElement(systemWide as AnyObject))
    }

    func testToAXElementWithValidElementReturnsElement() {
        let systemWide = AXUIElementCreateSystemWide()
        let result = AXSafeCast.toAXElement(systemWide as AnyObject)
        XCTAssertNotNil(result)
    }
}
