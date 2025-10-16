import SwiftUI

// Custom logger that writes to file
func debugLog(_ message: String) {
    let logPath = "/tmp/zaplr-debug.log"
    let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
    let logMessage = "[\(timestamp)] \(message)\n"

    if let data = logMessage.data(using: .utf8) {
        if FileManager.default.fileExists(atPath: logPath) {
            if let fileHandle = FileHandle(forWritingAtPath: logPath) {
                fileHandle.seekToEndOfFile()
                fileHandle.write(data)
                fileHandle.closeFile()
            }
        } else {
            try? data.write(to: URL(fileURLWithPath: logPath))
        }
    }
}

@main
struct ZAPLRApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    let menuBarManager = MenuBarManager()
    let hotkeyManager = HotkeyManager()
    let overlayController = OverlayWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        menuBarManager.setup()
        menuBarManager.onQuitClicked = {
            NSApp.terminate(nil)
        }

        if hotkeyManager.registerHotkey() {
            print("Hotkey registered successfully")
        }

        // Register icon mode hotkey
        if hotkeyManager.registerIconModeHotkey() {
            print("Icon mode hotkey registered successfully")
        }

        hotkeyManager.onHotkeyPressed = { [weak self] capturedApp in
            self?.showOverlay(targetApp: capturedApp)
        }

        hotkeyManager.onIconModeHotkeyPressed = { [weak self] capturedApp in
            self?.showIconModeOverlay(targetApp: capturedApp)
        }

        overlayController.onElementSelected = { [weak self] element, keepOpen in
            self?.clickElement(element, keepOpen: keepOpen)
        }

        // Setup local event monitor for arrow keys and cmd+numbers
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            return self?.handleKeyEvent(event) ?? event
        }
    }

    private func showOverlay(targetApp: NSRunningApplication?, mode: OverlayMode = .normal) {
        // Debug: write to custom log file
        debugLog("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        debugLog("🚀 showOverlay() called")
        debugLog("   Provided targetApp: \(targetApp?.bundleIdentifier ?? "nil")")
        debugLog("   Frontmost app now: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "nil")")
        debugLog("   Mode: \(mode)")

        // If the captured app is Zaplr itself, use the stored currentTargetApp instead
        var actualTargetApp = targetApp
        if targetApp?.bundleIdentifier == "com.rbaumier.ZAPLR" {
            actualTargetApp = overlayController.currentTargetApp
            debugLog("⚠️ Captured app is Zaplr itself, using stored target: \(actualTargetApp?.bundleIdentifier ?? "nil")")
        }

        if let bundleId = actualTargetApp?.bundleIdentifier, let pid = actualTargetApp?.processIdentifier {
            debugLog("🎯 Target app: \(bundleId) (PID: \(pid))")
        } else {
            debugLog("⚠️ No target app available!")
        }

        overlayController.show(targetApp: actualTargetApp, mode: mode)
    }

    private func showIconModeOverlay(targetApp: NSRunningApplication?) {
        debugLog("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        debugLog("🎨 showIconModeOverlay() called")
        debugLog("   Provided targetApp: \(targetApp?.bundleIdentifier ?? "nil")")

        // If the captured app is Zaplr itself, use the stored currentTargetApp instead
        var actualTargetApp = targetApp
        if targetApp?.bundleIdentifier == "com.rbaumier.ZAPLR" {
            actualTargetApp = overlayController.currentTargetApp
            debugLog("⚠️ Captured app is Zaplr itself, using stored target: \(actualTargetApp?.bundleIdentifier ?? "nil")")
        }

        if let bundleId = actualTargetApp?.bundleIdentifier, let pid = actualTargetApp?.processIdentifier {
            debugLog("🎯 Target app for Icon Mode: \(bundleId) (PID: \(pid))")
        } else {
            debugLog("⚠️ No target app available for Icon Mode!")
        }

        overlayController.show(targetApp: actualTargetApp, mode: .icon)
    }

    private func clickElement(_ element: UIElement, keepOpen: Bool) {
        debugLog("🖱️ clickElement() called")
        debugLog("   Element: '\(element.title)'")
        debugLog("   keepOpen: \(keepOpen)")
        debugLog("   currentTargetApp before click: \(overlayController.currentTargetApp?.bundleIdentifier ?? "nil")")

        // Capture current target app BEFORE clicking (clicking might change focus)
        let targetBeforeClick = overlayController.currentTargetApp
        debugLog("   Target before click: \(targetBeforeClick?.bundleIdentifier ?? "nil")")

        let result = AXUIElementPerformAction(element.axElement, kAXPressAction as CFString)

        if result != .success {
            print("Failed to click element: \(result.rawValue)")

            // Show notification
            let notification = NSUserNotification()
            notification.title = "Click Failed"
            notification.informativeText = "Could not click '\(element.title)'. The element may no longer be available."
            notification.soundName = NSUserNotificationDefaultSoundName

            NSUserNotificationCenter.default.deliver(notification)

            // Retry once after delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                let retryResult = AXUIElementPerformAction(element.axElement, kAXPressAction as CFString)
                if retryResult == .success {
                    print("Retry successful")
                }
            }
        }

        // Re-store the target app in case it got lost during click
        overlayController.currentTargetApp = targetBeforeClick
        debugLog("   Target restored after click: \(overlayController.currentTargetApp?.bundleIdentifier ?? "nil")")

        // Close overlay unless keepOpen is true
        if !keepOpen {
            overlayController.hide()
        }
    }

    private func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
        // Escape key - always close overlay if window is visible
        if event.keyCode == 53 {
            overlayController.hide()
            return nil
        }

        // Only handle other keys if overlay has results
        guard overlayController.results.count > 0 else { return event }

        // Arrow keys - normal navigation
        if event.keyCode == 125 { // Down arrow key
            overlayController.moveSelection(by: 1)  // Move down in list
            return nil
        } else if event.keyCode == 126 { // Up arrow key
            overlayController.moveSelection(by: -1)  // Move up in list
            return nil
        }

        // Cmd+1 through Cmd+9, then Cmd+A through Cmd+Z
        if event.modifierFlags.contains(.command) {
            let keyMap: [UInt16: Int] = [
                // Numbers 1-9
                18: 0, 19: 1, 20: 2, 21: 3, 23: 4,
                22: 5, 26: 6, 28: 7, 25: 8,
                // Letters A-Z (starting at index 9)
                0: 9,   // A
                11: 10,  // B
                8: 11,   // C
                2: 12,   // D
                14: 13,  // E
                3: 14,   // F
                5: 15,   // G
                4: 16,   // H
                34: 17,  // I
                38: 18,  // J
                40: 19,  // K
                37: 20,  // L
                46: 21,  // M
                45: 22,  // N
                31: 23,  // O
                35: 24,  // P
                12: 25,  // Q
                15: 26,  // R
                1: 27,   // S
                17: 28,  // T
                32: 29,  // U
                9: 30,   // V
                13: 31,  // W
                7: 32,   // X
                16: 33,  // Y
                6: 34    // Z
            ]

            if let index = keyMap[event.keyCode], index < overlayController.results.count {
                let result = overlayController.results[index]
                let keepOpen = event.modifierFlags.contains(.shift)
                overlayController.onElementSelected?(result.element, keepOpen)
                return nil
            }
        }

        return event
    }
}
