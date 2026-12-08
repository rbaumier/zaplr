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
        XCTAssertEqual(HotkeyRecorderView.format(keyCode: 49, modifiers: UInt32(optionKey)), "⌥ Space")
        XCTAssertEqual(HotkeyRecorderView.format(keyCode: 36, modifiers: UInt32(cmdKey | shiftKey | optionKey | controlKey)), "⌃⌥⇧⌘ Return")
        XCTAssertEqual(HotkeyRecorderView.format(keyCode: 126, modifiers: UInt32(cmdKey)), "⌘ ↑")
        XCTAssertEqual(HotkeyRecorderView.format(keyCode: 122, modifiers: UInt32(controlKey)), "⌃ F1")
    }

    func testKeyCodeForCharacterRoundTripsThroughTheLayout() throws {
        let keyCode = try XCTUnwrap(KeyboardLayout.keyCode(for: "z"))
        XCTAssertEqual(KeyboardLayout.character(for: keyCode), "Z")
        XCTAssertEqual(Hotkey.trigger.defaultKeyCode, keyCode)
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
        XCTAssertTrue(Hotkey.refresh.binding(in: defaults) == (15, UInt32(cmdKey | shiftKey | optionKey | controlKey)))
    }

    func testBindingKeepsKeyCodeZero() {
        defaults.set(0, forKey: Hotkey.refresh.keyCodeDefaultsKey)
        defaults.set(cmdKey, forKey: Hotkey.refresh.modifiersDefaultsKey)
        XCTAssertTrue(Hotkey.refresh.binding(in: defaults) == (0, UInt32(cmdKey)))
    }

    func testBindingIgnoresStoredValuesWithoutUsableModifiers() {
        // (0, 0) is what clearing a shortcut stored before "Reset to default"; registering it would bind bare A.
        defaults.set(0, forKey: Hotkey.inputFilter.keyCodeDefaultsKey)
        defaults.set(0, forKey: Hotkey.inputFilter.modifiersDefaultsKey)
        XCTAssertTrue(Hotkey.inputFilter.binding(in: defaults) == (34, UInt32(optionKey)))

        defaults.set(6, forKey: Hotkey.inputFilter.keyCodeDefaultsKey)
        defaults.set(shiftKey, forKey: Hotkey.inputFilter.modifiersDefaultsKey)
        XCTAssertTrue(Hotkey.inputFilter.binding(in: defaults) == (34, UInt32(optionKey)))
    }

    func testDefaultsKeysMatchStoredPreferences() {
        XCTAssertEqual(Hotkey.trigger.keyCodeDefaultsKey, "triggerHotkeyKeyCode")
        XCTAssertEqual(Hotkey.refresh.modifiersDefaultsKey, "refreshHotkeyModifiers")
        XCTAssertEqual(Hotkey.inputFilter.keyCodeDefaultsKey, "inputFilterHotkeyKeyCode")
    }
}
