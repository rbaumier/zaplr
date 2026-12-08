import AppKit
import Carbon
import Observation

/// A Carbon key code with its Carbon modifiers.
struct KeyBinding: Hashable {
    let keyCode: UInt32
    let modifiers: UInt32
}

/// Global hotkeys. A binding lives in UserDefaults as Carbon key code + modifiers; without a valid stored
/// binding (keys absent, out of range, or refused by `rejection(for:)`), the default applies.
enum Hotkey: UInt32, CaseIterable {
    case trigger = 1
    case inputFilter = 4

    // Literal keys: renaming a case must not orphan the bindings users already saved.
    var keyCodeDefaultsKey: String {
        switch self {
        case .trigger: "triggerHotkeyKeyCode"
        case .inputFilter: "inputFilterHotkeyKeyCode"
        }
    }

    var modifiersDefaultsKey: String {
        switch self {
        case .trigger: "triggerHotkeyModifiers"
        case .inputFilter: "inputFilterHotkeyModifiers"
        }
    }

    /// ⌥ + the key typing the letter on the current layout (⌥Z stays on the Z key cap on AZERTY).
    @MainActor var defaultBinding: KeyBinding {
        switch self {
        case .trigger: KeyBinding(keyCode: KeyboardLayout.keyCode(for: "z") ?? UInt32(kVK_ANSI_Z), modifiers: UInt32(optionKey))
        case .inputFilter: KeyBinding(keyCode: KeyboardLayout.keyCode(for: "i") ?? UInt32(kVK_ANSI_I), modifiers: UInt32(optionKey))
        }
    }

    /// Why a combination can't be a Zaplr hotkey.
    enum Rejection: Equatable {
        case needsControlOrOption, systemShortcut, usedByAnotherHotkey

        var message: String {
            switch self {
            case .needsControlOrOption: "Add ⌃ or ⌥: ⌘ shortcuts belong to the app in front."
            case .systemShortcut: "macOS already uses this shortcut."
            case .usedByAnotherHotkey: "Already used by another Zaplr shortcut."
            }
        }
    }

    /// Whether the recorder tries the combination: a bare or ⇧ key is the start of a chord.
    static func isUsable(modifiers: UInt32) -> Bool {
        modifiers & UInt32(cmdKey | controlKey | optionKey) != 0
    }

    /// The one validity rule, for a recorded combination and for a stored binding.
    static func rejection(for binding: KeyBinding) -> Rejection? {
        // A ⌘ combination is an app's menu shortcut (⌘W, ⌘Q, ⌘Space): a global hotkey would steal it everywhere.
        guard binding.modifiers & UInt32(controlKey | optionKey) != 0 else { return .needsControlOrOption }
        // macOS accepts the registration, then one of the two silently loses the keystroke.
        let normalized = KeyBinding(keyCode: binding.keyCode, modifiers: binding.modifiers & modifierKeys)
        return systemShortcuts().contains(normalized) ? .systemShortcut : nil
    }

    /// The enabled shortcuts of System Settings › Keyboard › Keyboard Shortcuts, modifiers reduced to ⌃⌥⇧⌘.
    static func systemShortcuts() -> Set<KeyBinding> {
        var shortcuts: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&shortcuts) == noErr,
              let entries = shortcuts?.takeRetainedValue() as? [[String: Any]] else { return [] }
        return Set(entries.compactMap { entry in
            guard entry["kHISymbolicHotKeyEnabled"] as? Bool == true,
                  let keyCode = (entry["kHISymbolicHotKeyCode"] as? Int).flatMap(UInt32.init(exactly:)),
                  let modifiers = (entry["kHISymbolicHotKeyModifiers"] as? Int).flatMap(UInt32.init(exactly:)) else { return nil }
            return KeyBinding(keyCode: keyCode, modifiers: modifiers & modifierKeys)
        })
    }

    private static let modifierKeys = UInt32(cmdKey | controlKey | optionKey | shiftKey)

    /// The user's own binding; nil when none, an out-of-range one, or one `rejection(for:)` refuses
    /// (e.g. a ⌘ combination recorded by an older version) is stored.
    func storedBinding(in defaults: UserDefaults = .standard) -> KeyBinding? {
        // The key code goes through UCKeyTranslate as a UInt16.
        guard let modifiers = UInt32(exactly: defaults.integer(forKey: modifiersDefaultsKey)),
              let keyCode = UInt16(exactly: defaults.integer(forKey: keyCodeDefaultsKey)) else { return nil }
        let binding = KeyBinding(keyCode: UInt32(keyCode), modifiers: modifiers)
        return Self.rejection(for: binding) == nil ? binding : nil
    }

    /// The binding `HotkeyManager` registers.
    @MainActor func binding(in defaults: UserDefaults = .standard) -> KeyBinding {
        storedBinding(in: defaults) ?? defaultBinding
    }

    /// Stores `binding` as the user's own; nil restores the default.
    func save(_ binding: KeyBinding?, in defaults: UserDefaults = .standard) {
        guard let binding else {
            defaults.removeObject(forKey: keyCodeDefaultsKey)
            defaults.removeObject(forKey: modifiersDefaultsKey)
            return
        }
        defaults.set(Int(binding.keyCode), forKey: keyCodeDefaultsKey)
        defaults.set(Int(binding.modifiers), forKey: modifiersDefaultsKey)
    }
}

/// Registers the Carbon hotkeys and publishes the outcome for Settings.
/// Owned by the app delegate for the whole app lifetime: the event handler references it unretained.
@MainActor
@Observable
final class HotkeyManager: NSObject {
    /// What the last registration tried, refused hotkeys included: Settings shows these.
    private(set) var bindings: [Hotkey: KeyBinding] = [:]
    /// Hotkeys macOS refused at the last registration. RegisterEventHotKey accepts combinations other apps hold,
    /// so in practice this is two Zaplr hotkeys on one key, e.g. a custom binding meeting a default after a layout change.
    private(set) var refused: Set<Hotkey> = []

    @ObservationIgnored private let defaults: UserDefaults
    /// Gets the frontmost app captured when the hotkey fires, before Zaplr activates.
    @ObservationIgnored private let onHotkey: (Hotkey, NSRunningApplication?) -> Void
    @ObservationIgnored private var references: [Hotkey: EventHotKeyRef] = [:]
    @ObservationIgnored private var handler: EventHandlerRef?
    /// Hotkeys stay off while a shortcut is recorded; `registerAll` ends it.
    @ObservationIgnored private var isSuspended = false
    private static let signature = OSType(0x5A41504C) // 'ZAPL'

    init(defaults: UserDefaults = .standard, onHotkey: @escaping (Hotkey, NSRunningApplication?) -> Void) {
        self.defaults = defaults
        self.onHotkey = onHotkey
        super.init()
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard let hotkey = Hotkey(rawValue: id.id) else { return OSStatus(eventNotHandledErr) }
            let frontmostApp = NSWorkspace.shared.frontmostApplication
            DispatchQueue.main.async { manager.onHotkey(hotkey, frontmostApp) }
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &handler)
        if status != noErr { debugLog("Hotkey handler installation failed: \(status)") }
        // The defaults follow the layout. Zaplr is rarely active, and an inactive app gets distributed
        // notifications only when it activates unless it asks for immediate delivery.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(inputSourceChanged),
            name: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, suspensionBehavior: .deliverImmediately
        )
    }

    deinit {
        DistributedNotificationCenter.default().removeObserver(self)
        references.values.forEach { _ = UnregisterEventHotKey($0) }
        if let handler { RemoveEventHandler(handler) }
    }

    /// (Re)registers every hotkey from its current binding and ends a suspension.
    func registerAll() {
        isSuspended = false
        unregister()
        var bindings: [Hotkey: KeyBinding] = [:]
        var refused: Set<Hotkey> = []
        for hotkey in Hotkey.allCases {
            let binding = hotkey.binding(in: defaults)
            bindings[hotkey] = binding
            var reference: EventHotKeyRef?
            let status = RegisterEventHotKey(binding.keyCode, binding.modifiers, EventHotKeyID(signature: Self.signature, id: hotkey.rawValue), GetApplicationEventTarget(), 0, &reference)
            if status == noErr, let reference {
                references[hotkey] = reference
            } else {
                debugLog("Hotkey \(hotkey) registration failed: \(status)")
                refused.insert(hotkey)
            }
        }
        self.bindings = bindings
        self.refused = refused
    }

    /// Carbon hotkeys swallow their keystroke, so they are off while a shortcut is being recorded.
    func suspend() {
        isSuspended = true
        unregister()
    }

    /// Saves `candidate` (nil: the default) as `hotkey`'s binding and applies it, or says why it can't be.
    /// While suspended, the change is applied by the `registerAll` that ends the suspension.
    func rebind(_ hotkey: Hotkey, to candidate: KeyBinding?) -> Hotkey.Rejection? {
        if let candidate, let rejection = Hotkey.rejection(for: candidate) { return rejection }
        let resolved = candidate ?? hotkey.defaultBinding
        guard !Hotkey.allCases.contains(where: { $0 != hotkey && $0.binding(in: defaults) == resolved }) else { return .usedByAnotherHotkey }
        hotkey.save(candidate, in: defaults)
        if isSuspended {
            bindings[hotkey] = resolved
        } else {
            registerAll()
        }
        return nil
    }

    @objc private func inputSourceChanged() {
        guard !isSuspended else { return }
        registerAll()
    }

    private func unregister() {
        references.values.forEach { _ = UnregisterEventHotKey($0) }
        references = [:]
    }
}

/// Key code ↔ character on the current keyboard layout. Main thread only: TIS asserts it on macOS 14+.
@MainActor
enum KeyboardLayout {
    /// What the key cap shows (uppercased), e.g. "Z" for key code 13 on AZERTY.
    static func character(for keyCode: UInt32) -> String? { character(for: keyCode, in: currentSources()) }

    /// Key code producing `character` without modifiers.
    static func keyCode(for character: String) -> UInt32? { keyCode(for: character, in: currentSources()) }

    static func character(for keyCode: UInt32, in sources: [TISInputSource]) -> String? {
        firstAnswer(in: sources) { translate(keyCode, $0) }?.uppercased()
    }

    static func keyCode(for character: String, in sources: [TISInputSource]) -> UInt32? {
        firstAnswer(in: sources) { layout in
            (0..<128).first { translate($0, layout)?.lowercased() == character.lowercased() }
        }
    }

    /// The current layout, then the user's Latin (ASCII-capable) one: CJK input methods have no layout data,
    /// and Russian or Greek can't type "z", where ⌥Z must stay on the user's Latin Z key, not the ANSI position.
    private static func currentSources() -> [TISInputSource] {
        [TISCopyCurrentKeyboardLayoutInputSource, TISCopyCurrentASCIICapableKeyboardLayoutInputSource]
            .compactMap { $0()?.takeRetainedValue() }
    }

    /// `body`'s answer on the first source that has layout data and gives one.
    private static func firstAnswer<T>(in sources: [TISInputSource], _ body: (UnsafePointer<UCKeyboardLayout>) -> T?) -> T? {
        for source in sources {
            guard let layoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { continue }
            let data = Unmanaged<CFData>.fromOpaque(layoutData).takeUnretainedValue()
            let answer = withExtendedLifetime(source) {
                body(UnsafeRawPointer(CFDataGetBytePtr(data)).assumingMemoryBound(to: UCKeyboardLayout.self))
            }
            if let answer { return answer }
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
