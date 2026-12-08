import AppKit
import Carbon

/// Global hotkeys. Bindings live in UserDefaults as Carbon key code + modifiers; 0 means "use the default".
enum Hotkey: UInt32, CaseIterable {
    case trigger = 1
    case refresh = 2
    case inputFilter = 4

    var keyCodeDefaultsKey: String { "\(name)HotkeyKeyCode" }
    var modifiersDefaultsKey: String { "\(name)HotkeyModifiers" }

    var defaultKeyCode: UInt32 {
        switch self {
        case .trigger: 6 // Z on QWERTY; the registered default follows the current layout
        case .refresh: 15 // R
        case .inputFilter: 34 // I
        }
    }

    var defaultModifiers: UInt32 {
        switch self {
        case .trigger, .inputFilter: UInt32(optionKey)
        case .refresh: UInt32(cmdKey | shiftKey | optionKey | controlKey)
        }
    }

    private var name: String {
        switch self {
        case .trigger: "trigger"
        case .refresh: "refresh"
        case .inputFilter: "inputFilter"
        }
    }

    fileprivate var binding: (keyCode: UInt32, modifiers: UInt32) {
        let defaults = UserDefaults.standard
        let keyCode = UInt32(defaults.integer(forKey: keyCodeDefaultsKey))
        let modifiers = UInt32(defaults.integer(forKey: modifiersDefaultsKey))
        let defaultKeyCode = self == .trigger ? (HotkeyManager.keyCode(for: "z") ?? defaultKeyCode) : defaultKeyCode
        return (keyCode != 0 ? keyCode : defaultKeyCode, modifiers != 0 ? modifiers : defaultModifiers)
    }
}

/// Registers the Carbon hotkeys and a session event tap that steals ⌘, for the preferences while Zaplr wants it.
/// Owned by the app delegate for the whole app lifetime: callbacks reference it unretained.
final class HotkeyManager {
    /// The frontmost app is captured when the hotkey fires, before Zaplr activates.
    var onHotkey: ((Hotkey, NSRunningApplication?) -> Void)?
    var onPreferencesShortcut: (() -> Void)?
    var shouldInterceptPreferences: (() -> Bool)?

    private var references: [Hotkey: EventHotKeyRef] = [:]
    private var eventTap: CFMachPort?
    private static let signature = OSType(0x5A41504C) // 'ZAPL'

    init() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard let hotkey = Hotkey(rawValue: id.id) else { return OSStatus(eventNotHandledErr) }
            let frontmostApp = NSWorkspace.shared.frontmostApplication
            DispatchQueue.main.async { manager.onHotkey?(hotkey, frontmostApp) }
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), nil)
        if status != noErr { debugLog("Hotkey handler installation failed: \(status)") }
        installPreferencesTap()
    }

    /// (Re)registers every hotkey from its current binding.
    func registerAll() {
        for hotkey in Hotkey.allCases {
            references.removeValue(forKey: hotkey).map { _ = UnregisterEventHotKey($0) }
            let (keyCode, modifiers) = hotkey.binding
            var reference: EventHotKeyRef?
            let status = RegisterEventHotKey(keyCode, modifiers, EventHotKeyID(signature: Self.signature, id: hotkey.rawValue), GetApplicationEventTarget(), 0, &reference)
            if status == noErr, let reference {
                references[hotkey] = reference
            } else {
                debugLog("Hotkey \(hotkey) registration failed: \(status)")
            }
        }
    }

    private func installPreferencesTap() {
        let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                    eventsOfInterest: CGEventMask(1 << CGEventType.keyDown.rawValue), callback: { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userInfo).takeUnretainedValue()
            if type == .tapDisabledByTimeout, let tap = manager.eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            // Comma is 43 on QWERTY, 46 on AZERTY.
            let isComma = [43, 46].contains(event.getIntegerValueField(.keyboardEventKeycode))
            let modifiers = event.flags.intersection([.maskCommand, .maskShift, .maskAlternate, .maskControl])
            guard type == .keyDown, isComma, modifiers == .maskCommand, manager.shouldInterceptPreferences?() == true else {
                return Unmanaged.passUnretained(event)
            }
            DispatchQueue.main.async { manager.onPreferencesShortcut?() }
            return nil
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else {
            debugLog("⌘, event tap creation failed; Accessibility permission is probably missing")
            return
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0), .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        eventTap = tap
    }

    /// Key code producing `character` without modifiers on the current keyboard layout.
    static func keyCode(for character: String) -> UInt32? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let layoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let layout = unsafeBitCast(CFDataGetBytePtr(unsafeBitCast(layoutData, to: CFData.self)), to: UnsafePointer<UCKeyboardLayout>.self)
        var deadKeyState: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        return (0..<128).first { keyCode in
            UCKeyTranslate(layout, UInt16(keyCode), UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                           &deadKeyState, characters.count, &length, &characters) == noErr
                && length > 0
                && String(utf16CodeUnits: characters, count: length).lowercased() == character.lowercased()
        }.map(UInt32.init)
    }
}
