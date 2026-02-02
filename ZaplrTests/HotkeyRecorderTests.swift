import XCTest
import Carbon
import SwiftUI
@testable import Zaplr

/// Tests for pure functions in HotkeyRecorderView and NSEvent.ModifierFlags.carbonModifiers
final class HotkeyRecorderTests: XCTestCase {

    // MARK: - Helper

    /// Create a minimal HotkeyRecorderView to call its methods.
    /// The view needs bindings but the tested methods don't use them.
    private func makeRecorder() -> HotkeyRecorderView {
        HotkeyRecorderView(
            id: "test",
            label: "Test",
            keyCode: .constant(0),
            modifiers: .constant(0),
            activeRecordingId: .constant(nil)
        )
    }

    // MARK: - keyCodeToString tests

    func testKeyCodeToString_A() {
        XCTAssertEqual(makeRecorder().keyCodeToString(0), "A")
    }

    func testKeyCodeToString_S() {
        XCTAssertEqual(makeRecorder().keyCodeToString(1), "S")
    }

    func testKeyCodeToString_D() {
        XCTAssertEqual(makeRecorder().keyCodeToString(2), "D")
    }

    func testKeyCodeToString_F() {
        XCTAssertEqual(makeRecorder().keyCodeToString(3), "F")
    }

    func testKeyCodeToString_H() {
        XCTAssertEqual(makeRecorder().keyCodeToString(4), "H")
    }

    func testKeyCodeToString_G() {
        XCTAssertEqual(makeRecorder().keyCodeToString(5), "G")
    }

    func testKeyCodeToString_Z() {
        XCTAssertEqual(makeRecorder().keyCodeToString(6), "Z")
    }

    func testKeyCodeToString_X() {
        XCTAssertEqual(makeRecorder().keyCodeToString(7), "X")
    }

    func testKeyCodeToString_C() {
        XCTAssertEqual(makeRecorder().keyCodeToString(8), "C")
    }

    func testKeyCodeToString_V() {
        XCTAssertEqual(makeRecorder().keyCodeToString(9), "V")
    }

    func testKeyCodeToString_B() {
        XCTAssertEqual(makeRecorder().keyCodeToString(11), "B")
    }

    func testKeyCodeToString_Q() {
        XCTAssertEqual(makeRecorder().keyCodeToString(12), "Q")
    }

    func testKeyCodeToString_W() {
        XCTAssertEqual(makeRecorder().keyCodeToString(13), "W")
    }

    func testKeyCodeToString_E() {
        XCTAssertEqual(makeRecorder().keyCodeToString(14), "E")
    }

    func testKeyCodeToString_R() {
        XCTAssertEqual(makeRecorder().keyCodeToString(15), "R")
    }

    func testKeyCodeToString_Space() {
        XCTAssertEqual(makeRecorder().keyCodeToString(49), "Space")
    }

    func testKeyCodeToString_Return() {
        XCTAssertEqual(makeRecorder().keyCodeToString(36), "Return")
    }

    func testKeyCodeToString_Tab() {
        XCTAssertEqual(makeRecorder().keyCodeToString(48), "Tab")
    }

    func testKeyCodeToString_Delete() {
        XCTAssertEqual(makeRecorder().keyCodeToString(51), "Delete")
    }

    func testKeyCodeToString_Escape() {
        XCTAssertEqual(makeRecorder().keyCodeToString(53), "Escape")
    }

    func testKeyCodeToString_unknownCode() {
        XCTAssertEqual(makeRecorder().keyCodeToString(999), "Key999")
    }

    func testKeyCodeToString_unmappedCode10() {
        // Code 10 is not in the switch (gap between V=9 and B=11)
        XCTAssertEqual(makeRecorder().keyCodeToString(10), "Key10")
    }

    // MARK: - formatHotkey tests

    func testFormatHotkey_cmdA() {
        let recorder = makeRecorder()
        let result = recorder.formatHotkey(keyCode: 0, modifiers: UInt32(cmdKey))
        XCTAssertEqual(result, "\u{2318} A")  // ⌘ A
    }

    func testFormatHotkey_optionSpace() {
        let recorder = makeRecorder()
        let result = recorder.formatHotkey(keyCode: 49, modifiers: UInt32(optionKey))
        XCTAssertEqual(result, "\u{2325} Space")  // ⌥ Space
    }

    func testFormatHotkey_controlShiftZ() {
        let recorder = makeRecorder()
        let mods = UInt32(controlKey) | UInt32(shiftKey)
        let result = recorder.formatHotkey(keyCode: 6, modifiers: mods)
        XCTAssertEqual(result, "\u{2303}\u{21E7} Z")  // ⌃⇧ Z
    }

    func testFormatHotkey_allModifiers() {
        let recorder = makeRecorder()
        let mods = UInt32(controlKey) | UInt32(optionKey) | UInt32(shiftKey) | UInt32(cmdKey)
        let result = recorder.formatHotkey(keyCode: 0, modifiers: mods)
        XCTAssertEqual(result, "\u{2303}\u{2325}\u{21E7}\u{2318} A")  // ⌃⌥⇧⌘ A
    }

    func testFormatHotkey_noModifiers() {
        let recorder = makeRecorder()
        let result = recorder.formatHotkey(keyCode: 0, modifiers: 0)
        XCTAssertEqual(result, " A")  // Just space + key
    }

    // MARK: - NSEvent.ModifierFlags.carbonModifiers tests

    func testCarbonModifiers_command() {
        let flags: NSEvent.ModifierFlags = [.command]
        XCTAssertEqual(flags.carbonModifiers, UInt32(cmdKey))
    }

    func testCarbonModifiers_option() {
        let flags: NSEvent.ModifierFlags = [.option]
        XCTAssertEqual(flags.carbonModifiers, UInt32(optionKey))
    }

    func testCarbonModifiers_shift() {
        let flags: NSEvent.ModifierFlags = [.shift]
        XCTAssertEqual(flags.carbonModifiers, UInt32(shiftKey))
    }

    func testCarbonModifiers_control() {
        let flags: NSEvent.ModifierFlags = [.control]
        XCTAssertEqual(flags.carbonModifiers, UInt32(controlKey))
    }

    func testCarbonModifiers_combined() {
        let flags: NSEvent.ModifierFlags = [.command, .shift]
        let expected = UInt32(cmdKey) | UInt32(shiftKey)
        XCTAssertEqual(flags.carbonModifiers, expected)
    }

    func testCarbonModifiers_none() {
        let flags: NSEvent.ModifierFlags = []
        XCTAssertEqual(flags.carbonModifiers, 0)
    }

    func testCarbonModifiers_allFour() {
        let flags: NSEvent.ModifierFlags = [.command, .option, .shift, .control]
        let expected = UInt32(cmdKey) | UInt32(optionKey) | UInt32(shiftKey) | UInt32(controlKey)
        XCTAssertEqual(flags.carbonModifiers, expected)
    }
}
