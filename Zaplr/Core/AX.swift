import ApplicationServices

/// Thin, typed access to the Accessibility C API. Every AX read in the app goes through here.
enum AX {
    static func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    /// Single IPC round-trip for several attributes; missing attributes are absent from the result.
    static func attributes(_ element: AXUIElement, _ names: [String]) -> [String: AnyObject] {
        var values: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, names as CFArray, AXCopyMultipleAttributeOptions(rawValue: 0), &values) == .success,
              let values = values as? [AnyObject] else { return [:] }
        var result: [String: AnyObject] = [:]
        for (name, value) in zip(names, values) where CFGetTypeID(value) != CFNullGetTypeID() {
            result[name] = value
        }
        return result
    }

    static func string(_ element: AXUIElement, _ name: String) -> String? {
        attribute(element, name) as? String
    }

    /// Trimmed, non-empty string attribute.
    static func text(_ element: AXUIElement, _ name: String) -> String? {
        guard let value = string(element, name)?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    static func role(_ element: AXUIElement) -> String? {
        string(element, kAXRoleAttribute)
    }

    static func children(_ element: AXUIElement) -> [AXUIElement] {
        attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    static func element(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = attribute(element, name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    static func parent(_ element: AXUIElement) -> AXUIElement? {
        self.element(element, kAXParentAttribute)
    }

    /// Frame from (possibly preloaded) position and size attributes; zero components when absent.
    static func frame(_ element: AXUIElement, preloaded: [String: AnyObject] = [:]) -> CGRect {
        let position = preloaded[kAXPositionAttribute] ?? attribute(element, kAXPositionAttribute)
        let size = preloaded[kAXSizeAttribute] ?? attribute(element, kAXSizeAttribute)
        return CGRect(origin: value(position, .cgPoint) ?? .zero, size: value(size, .cgSize) ?? .zero)
    }

    /// AX global space (origin at the top-left of the primary screen, y down) ↔ AppKit global space
    /// (bottom-left of the primary screen, y up). Self-inverse; the primary screen is `NSScreen.screens[0]`.
    static func flipped(_ rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryScreenHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    static func value<T>(_ object: AnyObject?, _ type: AXValueType) -> T? {
        guard let object, CFGetTypeID(object) == AXValueGetTypeID() else { return nil }
        let pointer = UnsafeMutablePointer<T>.allocate(capacity: 1)
        defer { pointer.deallocate() }
        return AXValueGetValue(object as! AXValue, type, pointer) ? pointer.pointee : nil
    }

    static func hasPressAction(_ element: AXUIElement) -> Bool {
        var names: CFArray?
        return AXUIElementCopyActionNames(element, &names) == .success && (names as? [String])?.contains(kAXPressAction) == true
    }

    static func isSettable(_ element: AXUIElement, _ name: String) -> Bool {
        var settable: DarwinBoolean = false
        return AXUIElementIsAttributeSettable(element, name as CFString, &settable) == .success && settable.boolValue
    }
}
