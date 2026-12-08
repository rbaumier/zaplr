import Carbon
import XCTest
@testable import Zaplr

@MainActor
final class HotkeyTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "HotkeyTests")
        defaults.removePersistentDomain(forName: "HotkeyTests")
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: "HotkeyTests")
        super.tearDown()
    }

    // Letter names follow the keyboard layout, so only layout-independent keys are asserted.
    func testFormatOrdersModifiersLikeMacOS() {
        XCTAssertEqual(HotkeyRecorderView.format(KeyBinding(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey))), "⌥ Space")
        XCTAssertEqual(HotkeyRecorderView.format(KeyBinding(keyCode: UInt32(kVK_Return), modifiers: UInt32(cmdKey | shiftKey | optionKey | controlKey))), "⌃⌥⇧⌘ Return")
        XCTAssertEqual(HotkeyRecorderView.format(KeyBinding(keyCode: UInt32(kVK_UpArrow), modifiers: UInt32(cmdKey))), "⌘ ↑")
        XCTAssertEqual(HotkeyRecorderView.format(KeyBinding(keyCode: UInt32(kVK_F1), modifiers: UInt32(controlKey))), "⌃ F1")
    }

    func testKeyCodeForCharacterRoundTripsThroughTheLayout() throws {
        let keyCode = KeyboardLayout.keyCode(for: "z")
        try XCTSkipIf(keyCode == nil, "The current keyboard layout has no Z key")
        XCTAssertEqual(keyCode.flatMap(KeyboardLayout.character(for:)), "Z")
        XCTAssertEqual(Hotkey.trigger.defaultBinding.keyCode, keyCode)
    }

    func testCarbonModifiers() {
        XCTAssertEqual(NSEvent.ModifierFlags([]).carbonModifiers, 0)
        XCTAssertEqual(NSEvent.ModifierFlags([.command, .shift]).carbonModifiers, UInt32(cmdKey | shiftKey))
        XCTAssertEqual(NSEvent.ModifierFlags([.control, .option, .shift, .command]).carbonModifiers, UInt32(controlKey | optionKey | shiftKey | cmdKey))
    }

    func testHotkeyNeedsCommandControlOrOption() {
        XCTAssertFalse(Hotkey.isUsable(modifiers: 0))
        XCTAssertFalse(Hotkey.isUsable(modifiers: UInt32(shiftKey)))
        XCTAssertTrue(Hotkey.isUsable(modifiers: UInt32(optionKey)))
        XCTAssertTrue(Hotkey.isUsable(modifiers: UInt32(controlKey | shiftKey)))
        XCTAssertTrue(Hotkey.isUsable(modifiers: UInt32(cmdKey)))
    }

    func testBindingDefaultsWhenNothingIsStored() {
        XCTAssertNil(Hotkey.inputFilter.storedBinding(in: defaults))
        let iKey = KeyboardLayout.keyCode(for: "i") ?? UInt32(kVK_ANSI_I)
        XCTAssertEqual(Hotkey.inputFilter.binding(in: defaults), KeyBinding(keyCode: iKey, modifiers: UInt32(optionKey)))
    }

    // A corrupt or hand-edited preference used to trap in UInt32(_:) at every launch.
    func testOutOfRangeStoredValuesFallBackToTheDefault() {
        let hotkey = Hotkey.trigger
        for (keyCode, modifiers) in [(6, -1), (6, Int(UInt32.max) + 1 + optionKey), (-1, optionKey), (Int(UInt16.max) + 1, optionKey)] {
            defaults.set(keyCode, forKey: hotkey.keyCodeDefaultsKey)
            defaults.set(modifiers, forKey: hotkey.modifiersDefaultsKey)
            XCTAssertNil(hotkey.storedBinding(in: defaults), "keyCode \(keyCode), modifiers \(modifiers)")
            XCTAssertEqual(hotkey.binding(in: defaults), hotkey.defaultBinding)
        }
    }

    func testBindingKeepsKeyCodeZero() {
        defaults.set(0, forKey: Hotkey.inputFilter.keyCodeDefaultsKey)
        defaults.set(cmdKey, forKey: Hotkey.inputFilter.modifiersDefaultsKey)
        XCTAssertEqual(Hotkey.inputFilter.binding(in: defaults), KeyBinding(keyCode: 0, modifiers: UInt32(cmdKey)))
    }

    func testBindingIgnoresStoredValuesWithoutUsableModifiers() {
        let defaultBinding = Hotkey.inputFilter.defaultBinding
        // (0, 0) is what clearing a shortcut stored before "Reset to default"; registering it would bind bare A.
        defaults.set(0, forKey: Hotkey.inputFilter.keyCodeDefaultsKey)
        defaults.set(0, forKey: Hotkey.inputFilter.modifiersDefaultsKey)
        XCTAssertEqual(Hotkey.inputFilter.binding(in: defaults), defaultBinding)

        defaults.set(6, forKey: Hotkey.inputFilter.keyCodeDefaultsKey)
        defaults.set(shiftKey, forKey: Hotkey.inputFilter.modifiersDefaultsKey)
        XCTAssertEqual(Hotkey.inputFilter.binding(in: defaults), defaultBinding)
    }

    func testSaveRoundTripsAndNilRestoresTheDefault() {
        let custom = KeyBinding(keyCode: UInt32(kVK_ANSI_K), modifiers: UInt32(cmdKey | shiftKey))
        Hotkey.inputFilter.save(custom, in: defaults)
        XCTAssertEqual(Hotkey.inputFilter.storedBinding(in: defaults), custom)
        XCTAssertEqual(Hotkey.inputFilter.binding(in: defaults), custom)
        XCTAssertNil(Hotkey.trigger.storedBinding(in: defaults))

        Hotkey.inputFilter.save(nil, in: defaults)
        XCTAssertNil(defaults.object(forKey: Hotkey.inputFilter.keyCodeDefaultsKey))
        XCTAssertNil(defaults.object(forKey: Hotkey.inputFilter.modifiersDefaultsKey))
        XCTAssertEqual(Hotkey.inputFilter.binding(in: defaults), Hotkey.inputFilter.defaultBinding)
    }

    func testDefaultsKeysMatchStoredPreferences() {
        XCTAssertEqual(Hotkey.trigger.keyCodeDefaultsKey, "triggerHotkeyKeyCode")
        XCTAssertEqual(Hotkey.trigger.modifiersDefaultsKey, "triggerHotkeyModifiers")
        XCTAssertEqual(Hotkey.inputFilter.keyCodeDefaultsKey, "inputFilterHotkeyKeyCode")
        XCTAssertEqual(Hotkey.inputFilter.modifiersDefaultsKey, "inputFilterHotkeyModifiers")
    }

    // MARK: - HotkeyManager (registers real Carbon hotkeys in the test host, on keys nothing else uses)

    private let hyperF18 = KeyBinding(keyCode: UInt32(kVK_F18), modifiers: UInt32(controlKey | optionKey | shiftKey | cmdKey))
    private let hyperF19 = KeyBinding(keyCode: UInt32(kVK_F19), modifiers: UInt32(controlKey | optionKey | shiftKey | cmdKey))

    private func manager(trigger: KeyBinding, inputFilter: KeyBinding) -> HotkeyManager {
        Hotkey.trigger.save(trigger, in: defaults)
        Hotkey.inputFilter.save(inputFilter, in: defaults)
        let manager = HotkeyManager(defaults: defaults) { _, _ in }
        manager.registerAll()
        addTeardownBlock { manager.suspend() }
        return manager
    }

    func testRegisterAllPublishesBindingsAndRefusals() {
        // Two hotkeys on one combination: what a custom binding meeting a layout-dependent default produces.
        let manager = manager(trigger: hyperF18, inputFilter: hyperF18)
        XCTAssertEqual(manager.bindings, [.trigger: hyperF18, .inputFilter: hyperF18])
        XCTAssertEqual(manager.refused, [.inputFilter])
    }

    func testRebindClearsARefusal() {
        let manager = manager(trigger: hyperF18, inputFilter: hyperF18)
        XCTAssertNil(manager.rebind(.inputFilter, to: hyperF19))
        XCTAssertEqual(manager.refused, [])
        XCTAssertEqual(manager.bindings[.inputFilter], hyperF19)
        XCTAssertEqual(Hotkey.inputFilter.storedBinding(in: defaults), hyperF19)
    }

    func testRebindRejectsCommandOnlyCombinations() {
        let manager = manager(trigger: hyperF18, inputFilter: hyperF19)
        for modifiers in [cmdKey, cmdKey | shiftKey] {
            XCTAssertEqual(manager.rebind(.trigger, to: KeyBinding(keyCode: UInt32(kVK_ANSI_W), modifiers: UInt32(modifiers))), .needsControlOrOption)
        }
        XCTAssertEqual(Hotkey.trigger.storedBinding(in: defaults), hyperF18)
    }

    func testRebindRejectsAnotherZaplrHotkeysCombination() {
        let manager = manager(trigger: hyperF18, inputFilter: hyperF19)
        XCTAssertEqual(manager.rebind(.trigger, to: hyperF19), .usedByAnotherHotkey)
        XCTAssertEqual(Hotkey.trigger.storedBinding(in: defaults), hyperF18)
    }

    func testResetIsRejectedWhenAnotherHotkeyHoldsTheDefault() {
        let manager = manager(trigger: hyperF18, inputFilter: Hotkey.trigger.defaultBinding)
        XCTAssertEqual(manager.rebind(.trigger, to: nil), .usedByAnotherHotkey)
        XCTAssertEqual(manager.rebind(.inputFilter, to: nil), nil)
        XCTAssertNil(Hotkey.inputFilter.storedBinding(in: defaults))
    }

    func testRebindRejectsEnabledSystemShortcuts() throws {
        guard let shortcut = HotkeyManager.systemShortcuts().first(where: { $0.modifiers & UInt32(controlKey | optionKey) != 0 }) else {
            throw XCTSkip("No enabled macOS shortcut with ⌃ or ⌥ on this Mac")
        }
        let manager = manager(trigger: hyperF18, inputFilter: hyperF19)
        XCTAssertEqual(manager.rebind(.trigger, to: shortcut), .systemShortcut)
    }
}
