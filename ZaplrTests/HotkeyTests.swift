import Carbon
import XCTest
@testable import Zaplr

final class HotkeyTests: XCTestCase {
    func testFormatOrdersModifiersLikeMacOS() {
        XCTAssertEqual(HotkeyRecorderView.format(keyCode: 0, modifiers: UInt32(cmdKey)), "⌘ A")
        XCTAssertEqual(HotkeyRecorderView.format(keyCode: 49, modifiers: UInt32(optionKey)), "⌥ Space")
        XCTAssertEqual(HotkeyRecorderView.format(keyCode: 15, modifiers: UInt32(cmdKey | shiftKey | optionKey | controlKey)), "⌃⌥⇧⌘ R")
        XCTAssertEqual(HotkeyRecorderView.format(keyCode: 10, modifiers: 0), " Key10")
    }

    func testCarbonModifiers() {
        XCTAssertEqual(NSEvent.ModifierFlags([]).carbonModifiers, 0)
        XCTAssertEqual(NSEvent.ModifierFlags([.command, .shift]).carbonModifiers, UInt32(cmdKey | shiftKey))
        XCTAssertEqual(NSEvent.ModifierFlags([.control, .option, .shift, .command]).carbonModifiers, UInt32(controlKey | optionKey | shiftKey | cmdKey))
    }

    func testDefaultsKeysMatchStoredPreferences() {
        XCTAssertEqual(Hotkey.trigger.keyCodeDefaultsKey, "triggerHotkeyKeyCode")
        XCTAssertEqual(Hotkey.refresh.modifiersDefaultsKey, "refreshHotkeyModifiers")
        XCTAssertEqual(Hotkey.inputFilter.keyCodeDefaultsKey, "inputFilterHotkeyKeyCode")
    }
}
