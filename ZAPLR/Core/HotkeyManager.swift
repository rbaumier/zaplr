import Foundation
import Carbon
import AppKit

class HotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var iconModeHotKeyRef: EventHotKeyRef?  // New hotkey for Icon Mode
    private var eventHandler: EventHandlerRef?
    var onHotkeyPressed: ((NSRunningApplication?) -> Void)?
    var onIconModeHotkeyPressed: ((NSRunningApplication?) -> Void)?  // New callback

    private let hotkeyID = EventHotKeyID(signature: OSType(0x48545459), id: 1) // 'HTKY'
    private let iconModeHotkeyID = EventHotKeyID(signature: OSType(0x49434F4E), id: 2) // 'ICON'

    func registerHotkey(keyCode: UInt32 = 3, modifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)) -> Bool {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let handler: EventHandlerUPP = { (nextHandler, event, userData) -> OSStatus in
            guard let userData = userData else { return OSStatus(eventNotHandledErr) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()

            var hotkeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                             nil, MemoryLayout<EventHotKeyID>.size, nil, &hotkeyID)

            // CRITICAL: Capture frontmost app IMMEDIATELY, before any async dispatch
            // This happens in the event handler thread, before macOS changes focus
            let capturedApp = NSWorkspace.shared.frontmostApplication

            DispatchQueue.main.async {
                // Check which hotkey was pressed
                if hotkeyID.id == 1 {
                    // Normal mode hotkey
                    manager.onHotkeyPressed?(capturedApp)
                } else if hotkeyID.id == 2 {
                    // Icon mode hotkey
                    manager.onIconModeHotkeyPressed?(capturedApp)
                }
            }

            return noErr
        }

        let selfPointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            selfPointer,
            &eventHandler
        )

        guard installStatus == noErr else {
            print("Failed to install event handler: \(installStatus)")
            return false
        }

        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotkeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        guard registerStatus == noErr else {
            print("Failed to register hotkey: \(registerStatus)")
            return false
        }

        return true
    }

    func registerIconModeHotkey(keyCode: UInt32 = 34, modifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)) -> Bool {
        // keyCode 34 = I key
        // Same modifiers as main hotkey: Cmd+Alt+Ctrl+Shift

        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            iconModeHotkeyID,
            GetApplicationEventTarget(),
            0,
            &iconModeHotKeyRef
        )

        guard registerStatus == noErr else {
            print("Failed to register icon mode hotkey: \(registerStatus)")
            return false
        }

        print("✅ Icon mode hotkey registered (Cmd+Alt+Ctrl+Shift+I)")
        return true
    }

    func unregisterHotkey() {
        if let hotKeyRef = hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        if let iconModeHotKeyRef = iconModeHotKeyRef {
            UnregisterEventHotKey(iconModeHotKeyRef)
            self.iconModeHotKeyRef = nil
        }

        if let eventHandler = eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }

    deinit {
        unregisterHotkey()
    }
}
