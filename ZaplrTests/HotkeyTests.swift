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
        XCTAssertEqual(Hotkey.inputFilter.binding(in: defaults), KeyBinding(keyCode: UInt32(kVK_ANSI_I), modifiers: UInt32(optionKey)))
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
    }
}
