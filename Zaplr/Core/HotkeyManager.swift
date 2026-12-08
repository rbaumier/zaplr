import AppKit
import Carbon

/// Global hotkeys. A binding lives in UserDefaults as Carbon key code + modifiers; without a usable stored
/// binding (keys absent, or modifiers missing ⌘/⌃/⌥), the default applies.
enum Hotkey: UInt32, CaseIterable {
    case trigger = 1
    case refresh = 2
    case inputFilter = 4

    var keyCodeDefaultsKey: String { "\(self)HotkeyKeyCode" }
    var modifiersDefaultsKey: String { "\(self)HotkeyModifiers" }

    @MainActor var defaultKeyCode: UInt32 {
        switch self {
        case .trigger: KeyboardLayout.keyCode(for: "z") ?? 6 // the key typing Z on the current layout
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

    /// Shift alone would steal capital letters from every app, so a hotkey needs ⌘, ⌃ or ⌥.
    static func isUsable(modifiers: UInt32) -> Bool {
        modifiers & UInt32(cmdKey | controlKey | optionKey) != 0
    }

    /// The binding `HotkeyManager` registers.
    @MainActor func binding(in defaults: UserDefaults = .standard) -> (keyCode: UInt32, modifiers: UInt32) {
        let modifiers = UInt32(defaults.integer(forKey: modifiersDefaultsKey))
        guard Self.isUsable(modifiers: modifiers) else { return (defaultKeyCode, defaultModifiers) }
        return (UInt32(defaults.integer(forKey: keyCodeDefaultsKey)), modifiers)
    }
}

/// Registers the Carbon hotkeys.
/// Owned by the app delegate for the whole app lifetime: the event handler references it unretained.
@MainActor
final class HotkeyManager {
    /// The frontmost app is captured when the hotkey fires, before Zaplr activates.
    var onHotkey: ((Hotkey, NSRunningApplication?) -> Void)?

    private var references: [Hotkey: EventHotKeyRef] = [:]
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
    }

    /// (Re)registers every hotkey from its current binding.
    func registerAll() {
        unregisterAll()
        for hotkey in Hotkey.allCases {
            let (keyCode, modifiers) = hotkey.binding()
            var reference: EventHotKeyRef?
            let status = RegisterEventHotKey(keyCode, modifiers, EventHotKeyID(signature: Self.signature, id: hotkey.rawValue), GetApplicationEventTarget(), 0, &reference)
            if status == noErr, let reference {
                references[hotkey] = reference
            } else {
                debugLog("Hotkey \(hotkey) registration failed: \(status)")
            }
        }
    }

    /// Carbon hotkeys swallow their keystroke, so they are off while a shortcut is being recorded.
    func unregisterAll() {
        references.values.forEach { _ = UnregisterEventHotKey($0) }
        references = [:]
    }
}

/// Key code ↔ character on the current keyboard layout. Main thread only: TIS asserts it on macOS 14+.
@MainActor
enum KeyboardLayout {
    /// What the key cap shows (uppercased), e.g. "Z" for key code 13 on AZERTY.
    static func character(for keyCode: UInt32) -> String? {
        withLayout { translate(keyCode, $0) }?.uppercased()
    }

    /// Key code producing `character` without modifiers.
    static func keyCode(for character: String) -> UInt32? {
        withLayout { layout in
            (0..<128).first { translate($0, layout)?.lowercased() == character.lowercased() }
        }
    }

    private static func withLayout<T>(_ body: (UnsafePointer<UCKeyboardLayout>) -> T?) -> T? {
        // Some input methods (e.g. CJK) have no Unicode layout data; their ASCII-capable layout does.
        for copySource in [TISCopyCurrentKeyboardLayoutInputSource, TISCopyCurrentASCIICapableKeyboardLayoutInputSource] {
            guard let source = copySource()?.takeRetainedValue(),
                  let layoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { continue }
            let data = Unmanaged<CFData>.fromOpaque(layoutData).takeUnretainedValue()
            return withExtendedLifetime(source) {
                body(UnsafeRawPointer(CFDataGetBytePtr(data)).assumingMemoryBound(to: UCKeyboardLayout.self))
            }
        }
        return nil
    }

    private static func translate(_ keyCode: UInt32, _ layout: UnsafePointer<UCKeyboardLayout>) -> String? {
        var deadKeyState: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = UCKeyTranslate(layout, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
                                    OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeyState, characters.count, &length, &characters)
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length)
    }
}
