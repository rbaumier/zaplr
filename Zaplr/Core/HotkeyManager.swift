import Foundation
import Carbon
import AppKit

class HotkeyManager {

    /// Find the keyCode for a given character in the current keyboard layout
    /// Returns nil if the character cannot be found
    static func findKeyCode(for character: String) -> UInt32? {
        guard let inputSource = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue() else {
            return nil
        }

        guard let layoutData = TISGetInputSourceProperty(inputSource, kTISPropertyUnicodeKeyLayoutData) else {
            return nil
        }

        let keyboardLayout = unsafeBitCast(layoutData, to: CFData.self)
        let layout = unsafeBitCast(CFDataGetBytePtr(keyboardLayout), to: UnsafePointer<UCKeyboardLayout>.self)

        var deadKeyState: UInt32 = 0
        let maxStringLength = 255
        var actualStringLength = 0
        var unicodeString = [UniChar](repeating: 0, count: maxStringLength)

        // Search through all keyCodes (0-127)
        for keyCode in 0..<128 {
            let modifierKeyState: UInt32 = 0 // no modifiers

            let status = UCKeyTranslate(
                layout,
                UInt16(keyCode),
                UInt16(kUCKeyActionDown),
                modifierKeyState,
                UInt32(LMGetKbdType()),
                UInt32(kUCKeyTranslateNoDeadKeysMask),
                &deadKeyState,
                maxStringLength,
                &actualStringLength,
                &unicodeString
            )

            if status == noErr && actualStringLength > 0 {
                let result = String(utf16CodeUnits: unicodeString, count: actualStringLength)
                if result.lowercased() == character.lowercased() {
                    return UInt32(keyCode)
                }
            }
        }

        return nil
    }

    // MARK: - Default Hotkey Values (Single Source of Truth)
    static let defaultTriggerKeyCode: UInt32 = 6 // Z (QWERTY layout)
    static let defaultTriggerModifiers: UInt32 = UInt32(optionKey) // Option only
    static let defaultRefreshKeyCode: UInt32 = 15 // R
    static let defaultRefreshModifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)
    static let defaultInputFilterKeyCode: UInt32 = 34 // I
    static let defaultInputFilterModifiers: UInt32 = UInt32(optionKey) // Option only

    private var hotKeyRef: EventHotKeyRef?
    private var refreshHotKeyRef: EventHotKeyRef?
    private var preferencesHotKeyRef: EventHotKeyRef?
    private var inputFilterHotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var eventTap: CFMachPort?
    private var eventTapCallbackCount = 0
    var onHotkeyPressed: ((NSRunningApplication?) -> Void)?
    var onRefreshPressed: (() -> Void)?
    var onPreferencesPressed: (() -> Void)?
    var onInputFilterPressed: ((NSRunningApplication?) -> Void)?
    var shouldInterceptPreferences: (() -> Bool)?

    private let hotkeyID = EventHotKeyID(signature: OSType(0x48545459), id: 1) // 'HTKY'
    private let refreshHotkeyID = EventHotKeyID(signature: OSType(0x48544B52), id: 2) // 'HTKR'
    private let preferencesHotkeyID = EventHotKeyID(signature: OSType(0x50524546), id: 3) // 'PREF'
    private let inputFilterHotkeyID = EventHotKeyID(signature: OSType(0x494E5054), id: 4) // 'INPT'

    /// Setup the Carbon event handler for hotkeys
    /// SAFETY: Uses passUnretained because HotkeyManager is owned by AppDelegate
    /// which lives for the entire app lifetime. The deinit calls unregisterHotkey()
    /// which removes the handler before self is deallocated.
    func setupEventHandler() -> Bool {
        // Install event handler ONCE - handles all hotkeys
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let handler: EventHandlerUPP = { (nextHandler, event, userData) -> OSStatus in
            guard let userData = userData else { return OSStatus(eventNotHandledErr) }
            // SAFETY: We use takeUnretainedValue because HotkeyManager outlives this callback
            // (owned by AppDelegate which lives for entire app lifetime)
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()


            var hotkeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                             nil, MemoryLayout<EventHotKeyID>.size, nil, &hotkeyID)

            // CRITICAL DEBUGGING: Log EVERY hotkey event received
            debugLog("🔔 HOTKEY EVENT RECEIVED - ID: \(hotkeyID.id), signature: \(hotkeyID.signature)")

            if hotkeyID.id == 1 {
                // Trigger hotkey
                // CRITICAL: Capture frontmost app IMMEDIATELY, before any async dispatch
                // This happens in the event handler thread, before macOS changes focus
                let capturedApp = NSWorkspace.shared.frontmostApplication


                DispatchQueue.main.async {
                    manager.onHotkeyPressed?(capturedApp)
                }
            } else if hotkeyID.id == 2 {
                // Refresh hotkey
                DispatchQueue.main.async {
                    manager.onRefreshPressed?()
                }
            } else if hotkeyID.id == 3 {
                // Preferences hotkey
                DispatchQueue.main.async {
                    manager.onPreferencesPressed?()
                }
            } else if hotkeyID.id == 4 {
                // Input filter hotkey
                let capturedApp = NSWorkspace.shared.frontmostApplication
                DispatchQueue.main.async {
                    manager.onInputFilterPressed?(capturedApp)
                }
            }

            return noErr
        }

        // SAFETY: passUnretained is safe here - see setupEventHandler() comment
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

    /// Generic hotkey registration - reduces duplication across register* methods
    private func registerHotkeyGeneric(
        keyCode: UInt32,
        modifiers: UInt32,
        hotkeyID: EventHotKeyID,
        hotkeyRef: inout EventHotKeyRef?,
        name: String
    ) -> Bool {
        debugLog("🔧 Registering \(name) hotkey: keyCode=\(keyCode), modifiers=\(modifiers)")
        let status = RegisterEventHotKey(keyCode, modifiers, hotkeyID, GetApplicationEventTarget(), 0, &hotkeyRef)
        guard status == noErr else {
            debugLog("❌ Failed to register \(name): status=\(status)")
            return false
        }
        debugLog("✅ \(name) hotkey registered")
        return true
    }

    func registerHotkey(keyCode: UInt32? = nil, modifiers: UInt32 = UInt32(optionKey)) -> Bool {
        // Auto-detect keyCode for 'z' if not provided
        let finalKeyCode: UInt32
        if let providedKeyCode = keyCode {
            finalKeyCode = providedKeyCode
        } else {
            // Try to find 'z' keyCode for current layout
            if let detectedKeyCode = HotkeyManager.findKeyCode(for: "z") {
                finalKeyCode = detectedKeyCode
                debugLog("🔍 Auto-detected keyCode for 'z': \(detectedKeyCode)")
            } else {
                // Fallback to keyCode 6 (QWERTY Z position)
                finalKeyCode = 6
                debugLog("⚠️ Could not auto-detect 'z' keyCode, using fallback: 6 (QWERTY)")
            }
        }

        debugLog("🔧 Registering trigger hotkey: keyCode=\(finalKeyCode), modifiers=\(modifiers) (Option+Z)")
        let registerStatus = RegisterEventHotKey(
            finalKeyCode,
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

        debugLog("✅ Trigger hotkey registered: keyCode=\(finalKeyCode), modifiers=\(modifiers)")
        return true
    }

    func registerRefreshHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
        return registerHotkeyGeneric(
            keyCode: keyCode,
            modifiers: modifiers,
            hotkeyID: refreshHotkeyID,
            hotkeyRef: &refreshHotKeyRef,
            name: "refresh"
        )
    }

    func registerPreferencesHotkey(keyCode: UInt32 = 43, modifiers: UInt32 = UInt32(cmdKey | optionKey)) -> Bool {
        debugLog("🔧 Registering preferences hotkey: keyCode=\(keyCode), modifiers=\(modifiers)")
        debugLog("   Using CMD+Option+comma (CMD+Shift taken by Helium)")
        debugLog("   Carbon cmdKey constant: \(cmdKey) (0x\(String(format: "%X", cmdKey)))")
        debugLog("   Carbon optionKey constant: \(optionKey) (0x\(String(format: "%X", optionKey)))")
        debugLog("   Provided modifiers: \(modifiers) (0x\(String(format: "%X", modifiers)))")

        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            preferencesHotkeyID,
            GetApplicationEventTarget(),
            0,
            &preferencesHotKeyRef
        )

        guard registerStatus == noErr else {
            debugLog("❌ Failed to register preferences hotkey: status=\(registerStatus)")
            debugLog("   Status code breakdown:")
            debugLog("     0 = noErr (success)")
            debugLog("     -9868 = eventNotHandledErr")
            debugLog("     -9850 = eventAlreadyPostedErr")
            debugLog("     Received: \(registerStatus)")
            return false
        }

        debugLog("✅ Preferences hotkey registered: keyCode=\(keyCode), modifiers=\(modifiers)")
        debugLog("   NOTE: Registration success does NOT guarantee the hotkey will work")
        debugLog("   If another app already uses this combo, macOS may still pass it there")
        return true
    }

    func registerInputFilterHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
        return registerHotkeyGeneric(
            keyCode: keyCode,
            modifiers: modifiers,
            hotkeyID: inputFilterHotkeyID,
            hotkeyRef: &inputFilterHotKeyRef,
            name: "input filter"
        )
    }

    func updateTriggerHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
        unregisterTriggerHotkey()
        return registerHotkey(keyCode: keyCode, modifiers: modifiers)
    }

    func updateRefreshHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
        unregisterRefreshHotkey()
        return registerRefreshHotkey(keyCode: keyCode, modifiers: modifiers)
    }

    /// Generic hotkey unregistration
    private func unregisterHotkeyGeneric(hotkeyRef: inout EventHotKeyRef?, name: String) {
        if let ref = hotkeyRef {
            UnregisterEventHotKey(ref)
            hotkeyRef = nil
            debugLog("🔧 Unregistered \(name) hotkey")
        }
    }

    private func unregisterTriggerHotkey() {
        unregisterHotkeyGeneric(hotkeyRef: &hotKeyRef, name: "trigger")
    }

    private func unregisterRefreshHotkey() {
        unregisterHotkeyGeneric(hotkeyRef: &refreshHotKeyRef, name: "refresh")
    }

    private func unregisterPreferencesHotkey() {
        unregisterHotkeyGeneric(hotkeyRef: &preferencesHotKeyRef, name: "preferences")
    }

    private func unregisterInputFilterHotkey() {
        unregisterHotkeyGeneric(hotkeyRef: &inputFilterHotKeyRef, name: "input filter")
    }

    func setupCmdCommaInterceptor() -> Bool {
        debugLog("🔧 Setting up CGEventTap for CMD+comma interception")

        // Use static counter to track callback invocations
        struct CallbackState {
            static var callCount = 0
            static var lastLogTime = Date()
        }

        let eventMask = (1 << CGEventType.keyDown.rawValue)

        debugLog("   eventMask: \(eventMask)")
        debugLog("   CGEventType.keyDown.rawValue: \(CGEventType.keyDown.rawValue)")

        guard let eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(eventMask),
            callback: { (proxy, type, event, refcon) -> Unmanaged<CGEvent>? in
                // SAFETY: Wrap everything in autoreleasepool to prevent memory issues
                autoreleasepool {
                    // Increment and log callback count
                    CallbackState.callCount += 1
                    let now = Date()
                    if now.timeIntervalSince(CallbackState.lastLogTime) > 5.0 {
                        debugLog("🔔 EventTap callback invoked \(CallbackState.callCount) times so far")
                        CallbackState.lastLogTime = now
                    }

                    // Get key info safely
                    let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                    let flags = event.flags

                    // Check for CMD+comma
                    // US QWERTY: 43
                    // French AZERTY: 46 (identified from logs)
                    let possibleCommaCodes: Set<Int64> = [43, 46] // comma keyCodes

                    if possibleCommaCodes.contains(keyCode) {
                        // Check for CMD modifier (only CMD, no other modifiers)
                        // Verify CMD is present and Shift/Option/Control are NOT present
                        let hasCmd = flags.contains(.maskCommand)
                        let hasShift = flags.contains(.maskShift)
                        let hasOption = flags.contains(.maskAlternate)
                        let hasControl = flags.contains(.maskControl)

                        if hasCmd && !hasShift && !hasOption && !hasControl {
                            // Only intercept if Zaplr should handle preferences shortcut
                            // Check if Zaplr is active or overlay is visible
                            if let refcon = refcon {
                                let manager = Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue()

                                // Ask if we should intercept
                                let shouldIntercept = manager.shouldInterceptPreferences?() ?? false

                                if shouldIntercept {
                                    debugLog("🔔 CGEventTap intercepted CMD+comma (keyCode \(keyCode))!")

                                    if TestingEnvironment.shared.isTestMode {
                                        ActionLogger.shared.log("key_pressed", context: ["key": "cmd+comma"])
                                    }

                                    DispatchQueue.main.async {
                                        debugLog("   → Calling onPreferencesPressed")
                                        if TestingEnvironment.shared.isTestMode {
                                            ActionLogger.shared.log("preferences_opened")
                                        }
                                        manager.onPreferencesPressed?()
                                    }

                                    // Consume the event - don't pass to other apps
                                    return nil
                                } else {
                                    debugLog("🔔 CMD+comma detected but Zaplr not active - passing through")
                                }
                            }
                        }
                    }

                    // Pass through all other events
                    return Unmanaged.passRetained(event)
                }
            },
            // SAFETY: passUnretained is safe - HotkeyManager outlives this tap (owned by AppDelegate)
            userInfo: UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        ) else {
            debugLog("❌ Failed to create CGEventTap - check Accessibility permissions")
            debugLog("   AXIsProcessTrusted: \(AXIsProcessTrusted())")
            return false
        }

        debugLog("✅ EventTap created successfully")

        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
        debugLog("✅ RunLoopSource created")

        // CRITICAL: Must add to MAIN runloop, not current runloop
        let mainRunLoop = CFRunLoopGetMain()
        CFRunLoopAddSource(mainRunLoop, runLoopSource, .commonModes)
        debugLog("✅ RunLoopSource added to MAIN RunLoop (not current)")

        CGEvent.tapEnable(tap: eventTap, enable: true)
        debugLog("✅ EventTap enabled")

        // Verify tap is actually working
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            let isEnabled = CGEvent.tapIsEnabled(tap: eventTap)
            debugLog("🔍 EventTap status after 1 second: \(isEnabled ? "ENABLED" : "DISABLED")")
            if !isEnabled {
                debugLog("⚠️ WARNING: EventTap was disabled by the system!")
                debugLog("   This usually means:")
                debugLog("   1. Accessibility permissions are not granted")
                debugLog("   2. The tap callback has issues")
                debugLog("   3. macOS security blocked the tap")
            }
        }

        self.eventTap = eventTap
        debugLog("✅ CGEventTap installed - CMD+comma will be intercepted system-wide")
        debugLog("   NOTE: If events are not intercepted, check 'EventTap status' log above")
        return true
    }

    func unregisterHotkey() {
        unregisterTriggerHotkey()
        unregisterRefreshHotkey()
        unregisterPreferencesHotkey()
        unregisterInputFilterHotkey()

        if let eventHandler = eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }

        if let eventTap = eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            self.eventTap = nil
            debugLog("🔧 CGEventTap disabled")
        }
    }

    deinit {
        unregisterHotkey()
    }
}
