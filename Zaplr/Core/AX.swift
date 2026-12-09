import ApplicationServices

/// Thin, typed access to the Accessibility C API. Every AX read in the app goes through here.
/// Nonisolated: extraction and clicks call it off the main thread.
nonisolated enum AX {
    /// A hung target app would otherwise block each AX call for the ~6 s default. Call once at launch.
    static func configureMessagingTimeout() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.5)
    }

    /// The app did not answer in time (AX reports a messaging timeout as `.cannotComplete`): it is hung or busy.
    struct NotResponding: Error {}

    static func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        try? respondingAttribute(element, name)
    }

    /// `attribute`, except that a read the app did not answer throws instead of reading as absent.
    static func respondingAttribute(_ element: AXUIElement, _ name: String) throws(NotResponding) -> AnyObject? {
        var value: AnyObject?
        switch AXUIElementCopyAttributeValue(element, name as CFString, &value) {
        case .success: return value
        case .cannotComplete: throw NotResponding()
        default: return nil
        }
    }

    static func respondingElement(_ element: AXUIElement, _ name: String) throws(NotResponding) -> AXUIElement? {
        try asElement(respondingAttribute(element, name))
    }

    /// Single IPC round-trip for several attributes; missing or failed attributes are absent from the result.
    static func attributes(_ element: AXUIElement, _ names: [String]) -> [String: AnyObject] {
        (try? respondingAttributes(element, names)) ?? [:]
    }

    /// `attributes`, except that a read the app did not answer throws instead of reading as empty.
    static func respondingAttributes(_ element: AXUIElement, _ names: [String]) throws(NotResponding) -> [String: AnyObject] {
        var values: CFArray?
        let status = AXUIElementCopyMultipleAttributeValues(element, names as CFArray, AXCopyMultipleAttributeOptions(rawValue: 0), &values)
        if status == .cannotComplete { throw NotResponding() }
        guard status == .success, let values = values as? [AnyObject] else { return [:] }
        var result: [String: AnyObject] = [:]
        for (name, value) in zip(names, values) where !isMissing(value) {
            result[name] = value
        }
        return result
    }

    /// Without options, an unsupported or failed attribute comes back as CFNull or an `.axError` AXValue.
    private static func isMissing(_ value: AnyObject) -> Bool {
        CFGetTypeID(value) == CFNullGetTypeID() || axValue(value).map { AXValueGetType($0) == .axError } == true
    }

    static func string(_ element: AXUIElement, _ name: String) -> String? {
        attribute(element, name) as? String
    }

    /// Trimmed, non-empty string attribute.
    static func text(_ element: AXUIElement, _ name: String) -> String? {
        trimmedText(attribute(element, name))
    }

    /// `text` from attributes already fetched by `attributes`.
    static func text(preloaded attributes: [String: AnyObject], _ name: String) -> String? {
        trimmedText(attributes[name])
    }

    private static func trimmedText(_ object: AnyObject?) -> String? {
        guard let value = (object as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    static func role(_ element: AXUIElement) -> String? {
        string(element, kAXRoleAttribute)
    }

    static func children(_ element: AXUIElement) -> [AXUIElement] {
        attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    static func element(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        asElement(attribute(element, name))
    }

    static func parent(_ element: AXUIElement) -> AXUIElement? {
        self.element(element, kAXParentAttribute)
    }

    /// Frame from position and size, read in one IPC; zero components when absent.
    static func frame(_ element: AXUIElement) -> CGRect {
        frame(preloaded: attributes(element, [kAXPositionAttribute, kAXSizeAttribute]))
    }

    /// Frame from attributes already fetched by `attributes`; zero components when absent.
    static func frame(preloaded attributes: [String: AnyObject]) -> CGRect {
        CGRect(origin: point(attributes[kAXPositionAttribute]) ?? .zero, size: size(attributes[kAXSizeAttribute]) ?? .zero)
    }

    /// AX global space (origin at the top-left of the primary screen, y down) ↔ AppKit global space
    /// (bottom-left of the primary screen, y up). Self-inverse; the primary screen is `NSScreen.screens[0]`.
    static func flipped(_ rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryScreenHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    static func hasPressAction(_ element: AXUIElement) -> Bool {
        var names: CFArray?
        return AXUIElementCopyActionNames(element, &names) == .success && (names as? [String])?.contains(kAXPressAction) == true
    }

    static func isSettable(_ element: AXUIElement, _ name: String) -> Bool {
        var settable: DarwinBoolean = false
        return AXUIElementIsAttributeSettable(element, name as CFString, &settable) == .success && settable.boolValue
    }

    private static func asElement(_ object: AnyObject?) -> AXUIElement? {
        guard let object, CFGetTypeID(object) == AXUIElementGetTypeID() else { return nil }
        return (object as! AXUIElement)
    }

    private static func axValue(_ object: AnyObject?) -> AXValue? {
        guard let object, CFGetTypeID(object) == AXValueGetTypeID() else { return nil }
        return (object as! AXValue)
    }

    private static func point(_ object: AnyObject?) -> CGPoint? {
        guard let value = axValue(object) else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value, .cgPoint, &point) ? point : nil
    }

    private static func size(_ object: AnyObject?) -> CGSize? {
        guard let value = axValue(object) else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value, .cgSize, &size) ? size : nil
    }
}
