import Foundation
import Carbon
import AppKit

class HotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var refreshHotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    var onHotkeyPressed: ((NSRunningApplication?) -> Void)?
    var onRefreshPressed: (() -> Void)?

    private let hotkeyID = EventHotKeyID(signature: OSType(0x48545459), id: 1) // 'HTKY'
    private let refreshHotkeyID = EventHotKeyID(signature: OSType(0x48544B52), id: 2) // 'HTKR'

    func setupEventHandler() -> Bool {
        // Install event handler ONCE - handles all hotkeys
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let handler: EventHandlerUPP = { (nextHandler, event, userData) -> OSStatus in
            guard let userData = userData else { return OSStatus(eventNotHandledErr) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()

            PerformanceProfiler.shared.reset()
            PerformanceProfiler.shared.start("1_hotkey_to_callback")

            var hotkeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                             nil, MemoryLayout<EventHotKeyID>.size, nil, &hotkeyID)

            if hotkeyID.id == 1 {
                // Trigger hotkey
                // CRITICAL: Capture frontmost app IMMEDIATELY, before any async dispatch
                // This happens in the event handler thread, before macOS changes focus
                let capturedApp = NSWorkspace.shared.frontmostApplication

                PerformanceProfiler.shared.end("1_hotkey_to_callback")
                PerformanceProfiler.shared.start("2_callback_to_showOverlay")

                DispatchQueue.main.async {
                    manager.onHotkeyPressed?(capturedApp)
                    PerformanceProfiler.shared.end("2_callback_to_showOverlay")
                }
            } else if hotkeyID.id == 2 {
                // Refresh hotkey
                DispatchQueue.main.async {
                    manager.onRefreshPressed?()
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

        return true
    }

    func registerHotkey(keyCode: UInt32 = 3, modifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)) -> Bool {
        debugLog("🔧 Registering trigger hotkey: keyCode=\(keyCode), modifiers=\(modifiers)")
        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotkeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        guard registerStatus == noErr else {
            debugLog("❌ Failed to register hotkey: status=\(registerStatus)")
            return false
        }

        debugLog("✅ Trigger hotkey registered: keyCode=\(keyCode), modifiers=\(modifiers)")
        return true
    }

    func registerRefreshHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            refreshHotkeyID,
            GetApplicationEventTarget(),
            0,
            &refreshHotKeyRef
        )

        guard registerStatus == noErr else {
            print("Failed to register refresh hotkey: \(registerStatus)")
            return false
        }

        return true
    }

    func updateTriggerHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
        unregisterTriggerHotkey()
        return registerHotkey(keyCode: keyCode, modifiers: modifiers)
    }

    func updateRefreshHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
        unregisterRefreshHotkey()
        return registerRefreshHotkey(keyCode: keyCode, modifiers: modifiers)
    }

    private func unregisterTriggerHotkey() {
        if let hotKeyRef = hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    private func unregisterRefreshHotkey() {
        if let refreshHotKeyRef = refreshHotKeyRef {
            UnregisterEventHotKey(refreshHotKeyRef)
            self.refreshHotKeyRef = nil
        }
    }

    func unregisterHotkey() {
        unregisterTriggerHotkey()
        unregisterRefreshHotkey()

        if let eventHandler = eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }

    deinit {
        unregisterHotkey()
    }
}
