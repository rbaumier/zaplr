import Foundation
import Carbon
import AppKit

class HotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    var onHotkeyPressed: ((NSRunningApplication?) -> Void)?

    private let hotkeyID = EventHotKeyID(signature: OSType(0x48545459), id: 1) // 'HTKY'

    func registerHotkey(keyCode: UInt32 = 3, modifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)) -> Bool {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let handler: EventHandlerUPP = { (nextHandler, event, userData) -> OSStatus in
            guard let userData = userData else { return OSStatus(eventNotHandledErr) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()

            PerformanceProfiler.shared.reset()
            PerformanceProfiler.shared.start("1_hotkey_to_callback")

            var hotkeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                             nil, MemoryLayout<EventHotKeyID>.size, nil, &hotkeyID)

            // CRITICAL: Capture frontmost app IMMEDIATELY, before any async dispatch
            // This happens in the event handler thread, before macOS changes focus
            let capturedApp = NSWorkspace.shared.frontmostApplication

            PerformanceProfiler.shared.end("1_hotkey_to_callback")
            PerformanceProfiler.shared.start("2_callback_to_showOverlay")

            DispatchQueue.main.async {
                manager.onHotkeyPressed?(capturedApp)
                PerformanceProfiler.shared.end("2_callback_to_showOverlay")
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

    func unregisterHotkey() {
        if let hotKeyRef = hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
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
