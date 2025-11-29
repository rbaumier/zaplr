import Foundation
import ApplicationServices

/// Safe casting utilities for AXUIElement to prevent force-unwrap crashes
/// Use these instead of `as!` when casting AX API return values
enum AXSafeCast {

    /// Safely cast AnyObject to AXUIElement
    /// Returns nil if the object is not an AXUIElement
    static func toAXElement(_ value: AnyObject?) -> AXUIElement? {
        guard let value = value else { return nil }
        guard CFGetTypeID(value as CFTypeRef) == AXUIElementGetTypeID() else {
            debugLog("⚠️ AXSafeCast: Expected AXUIElement but got \(type(of: value))")
            return nil
        }
        return (value as! AXUIElement)
    }

    /// Safely cast AnyObject to AXValue and extract CGPoint
    /// Returns nil if the object is not an AXValue of type cgPoint
    static func toCGPoint(_ value: AnyObject?) -> CGPoint? {
        guard let value = value else { return nil }
        guard CFGetTypeID(value as CFTypeRef) == AXValueGetTypeID() else {
            return nil
        }
        var point = CGPoint.zero
        guard AXValueGetValue(value as! AXValue, .cgPoint, &point) else {
            return nil
        }
        return point
    }

    /// Safely cast AnyObject to AXValue and extract CGSize
    /// Returns nil if the object is not an AXValue of type cgSize
    static func toCGSize(_ value: AnyObject?) -> CGSize? {
        guard let value = value else { return nil }
        guard CFGetTypeID(value as CFTypeRef) == AXValueGetTypeID() else {
            return nil
        }
        var size = CGSize.zero
        guard AXValueGetValue(value as! AXValue, .cgSize, &size) else {
            return nil
        }
        return size
    }

    /// Safely cast AnyObject to AXValue and extract CGRect
    /// Returns nil if the object is not an AXValue of type cgRect
    static func toCGRect(_ value: AnyObject?) -> CGRect? {
        guard let value = value else { return nil }
        guard CFGetTypeID(value as CFTypeRef) == AXValueGetTypeID() else {
            return nil
        }
        var rect = CGRect.zero
        guard AXValueGetValue(value as! AXValue, .cgRect, &rect) else {
            return nil
        }
        return rect
    }

    /// Check if value is an AXValue type
    static func isAXValue(_ value: AnyObject?) -> Bool {
        guard let value = value else { return false }
        return CFGetTypeID(value as CFTypeRef) == AXValueGetTypeID()
    }

    /// Check if value is an AXUIElement type
    static func isAXElement(_ value: AnyObject?) -> Bool {
        guard let value = value else { return false }
        return CFGetTypeID(value as CFTypeRef) == AXUIElementGetTypeID()
    }
}
