import Foundation
import AppKit
import Carbon

/// Utility class to discover actual keyCodes on different keyboard layouts
/// Usage: Call KeyCodeDiscovery.startMonitoring() to log all key presses
class KeyCodeDiscovery {

    private static var monitor: Any?

    /// Start global monitoring of all key events to discover keyCodes
    static func startMonitoring() {
        debugLog("🔍 KeyCode Discovery: Starting global key event monitoring...")
        debugLog("📝 Press keys to discover their keyCodes (press ESC to stop)")

        // Monitor global key events
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
            logKeyEvent(event)
        }

        // Monitor local key events too (when Zaplr is focused)
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            logKeyEvent(event)

            // Stop monitoring on ESC key
            if event.keyCode == 53 {
                stopMonitoring()
            }

            return event
        }
    }

    private static func logKeyEvent(_ event: NSEvent) {
        let modifiersString = buildModifiersString(event.modifierFlags)
        let keyCodeHex = String(format: "0x%02X", event.keyCode)

        debugLog("""
        ⌨️  KEY PRESSED:
            keyCode: \(event.keyCode) (\(keyCodeHex))
            modifiers: \(modifiersString)
            characters: '\(event.characters ?? "nil")'
            charactersIgnoringModifiers: '\(event.charactersIgnoringModifiers ?? "nil")'
            Carbon modifiers value: \(carbonModifiersValue(event.modifierFlags))
        """)
    }

    private static func buildModifiersString(_ flags: NSEvent.ModifierFlags) -> String {
        var parts: [String] = []
        if flags.contains(.command) { parts.append("CMD") }
        if flags.contains(.shift) { parts.append("SHIFT") }
        if flags.contains(.option) { parts.append("OPTION") }
        if flags.contains(.control) { parts.append("CTRL") }
        if flags.contains(.function) { parts.append("FN") }
        return parts.isEmpty ? "none" : parts.joined(separator: "+")
    }

    private static func carbonModifiersValue(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        var carbonMods: UInt32 = 0
        if flags.contains(.command) { carbonMods |= UInt32(cmdKey) }
        if flags.contains(.shift) { carbonMods |= UInt32(shiftKey) }
        if flags.contains(.option) { carbonMods |= UInt32(optionKey) }
        if flags.contains(.control) { carbonMods |= UInt32(controlKey) }
        return carbonMods
    }

    static func stopMonitoring() {
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
            debugLog("🔍 KeyCode Discovery: Monitoring stopped")
        }
    }

    /// Test registering a specific hotkey combination
    static func testRegisterHotkey(keyCode: UInt32, modifiers: UInt32, description: String) {
        debugLog("🧪 Testing hotkey registration: \(description)")
        debugLog("   keyCode=\(keyCode), modifiers=\(modifiers)")

        let testID = EventHotKeyID(signature: OSType(0x54455354), id: 999) // 'TEST'
        var hotKeyRef: EventHotKeyRef?

        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            testID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        if status == noErr {
            debugLog("   ✅ Registration SUCCESS")
            // Immediately unregister to clean up
            if let ref = hotKeyRef {
                UnregisterEventHotKey(ref)
            }
        } else {
            debugLog("   ❌ Registration FAILED - status: \(status)")
        }
    }
}
