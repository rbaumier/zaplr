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
struct ZaplrApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

enum ClickType {
    case normal         // Normal click
    case cmdClick       // Cmd+click (open in new tab/window)
    case rightClick     // Right-click (context menu)
}

class AppDelegate: NSObject, NSApplicationDelegate {
    let menuBarManager = MenuBarManager()
    let hotkeyManager = HotkeyManager()
    let overlayController = OverlayWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        // Test Rust bridge connection
        let rustExtractor = RustExtractor()
        if rustExtractor.testConnection() {
            debugLog("✅ Rust extraction engine initialized")
        } else {
            debugLog("❌ Rust extraction engine connection failed")
        }

        menuBarManager.setup()
        menuBarManager.onQuitClicked = {
            NSApp.terminate(nil)
        }

        if hotkeyManager.registerHotkey() {
            print("Hotkey registered successfully")
        }

        hotkeyManager.onHotkeyPressed = { [weak self] capturedApp in
            self?.showOverlay(targetApp: capturedApp)
        }

        overlayController.onElementSelected = { [weak self] element, clickType, keepOpen in
            self?.clickElement(element, clickType: clickType, keepOpen: keepOpen)
        }

        // PRE-WARM: Create overlay window immediately (hidden)
        overlayController.prewarmWindow()
        debugLog("✅ Overlay window pre-warmed")

        // Setup local event monitor for arrow keys and cmd+numbers
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            return self?.handleKeyEvent(event) ?? event
        }
    }

    private func showOverlay(targetApp: NSRunningApplication?) {
        PerformanceProfiler.shared.start("3_showOverlay_total")

        // Debug: write to custom log file
        debugLog("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        debugLog("🚀 showOverlay() called")
        debugLog("   Provided targetApp: \(targetApp?.bundleIdentifier ?? "nil")")
        debugLog("   Frontmost app now: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "nil")")

        PerformanceProfiler.shared.start("3a_target_resolution")
        // If the captured app is Zaplr itself, use the stored currentTargetApp instead
        var actualTargetApp = targetApp
        if targetApp?.bundleIdentifier == "com.rbaumier.Zaplr" {
            actualTargetApp = overlayController.currentTargetApp
            debugLog("⚠️ Captured app is Zaplr itself, using stored target: \(actualTargetApp?.bundleIdentifier ?? "nil")")
        }

        if let bundleId = actualTargetApp?.bundleIdentifier, let pid = actualTargetApp?.processIdentifier {
            debugLog("🎯 Target app: \(bundleId) (PID: \(pid))")
        } else {
            debugLog("⚠️ No target app available!")
        }
        PerformanceProfiler.shared.end("3a_target_resolution")

        PerformanceProfiler.shared.start("3b_overlay_show_call")
        overlayController.show(targetApp: actualTargetApp)
        PerformanceProfiler.shared.end("3b_overlay_show_call")

        PerformanceProfiler.shared.end("3_showOverlay_total")
    }

    private func clickElement(_ element: UIElement, clickType: ClickType, keepOpen: Bool) {
        debugLog("🖱️ clickElement() called")
        debugLog("   Element: '\(element.title)' role: \(element.role)")
        debugLog("   clickType: \(clickType)")
        debugLog("   keepOpen: \(keepOpen)")

        // Capture current target app BEFORE clicking
        let targetBeforeClick = overlayController.currentTargetApp
        debugLog("   Target before click: \(targetBeforeClick?.bundleIdentifier ?? "nil")")

        // Use stored frame for click position (works for both Finder and Rust elements)
        let clickPoint = CGPoint(
            x: element.frame.origin.x + element.frame.width / 2,
            y: element.frame.origin.y + element.frame.height / 2
        )
        debugLog("   Clicking at center: \(clickPoint)")

        // If we have a stored axElement (from Swift extraction), try normal click first
        if let axElement = element.axElement {
            debugLog("   Using AXUIElement for click")
            let result = AXUIElementPerformAction(axElement, kAXPressAction as CFString)
            debugLog("   AXPress result: \(result.rawValue)")

            if result == .success {
                // Success - restore target and close
                overlayController.currentTargetApp = targetBeforeClick
                if !keepOpen {
                    overlayController.hide()
                }
                return
            }

            debugLog("   AXPress failed, falling back to mouse simulation")
        } else {
            debugLog("   No AXUIElement (Rust extraction), using mouse simulation")
        }

        // Fallback: Use mouse click simulation (works for all cases)
        switch clickType {
        case .normal:
            debugLog("   Simulating double-click")

            // Simulate double-click (Finder needs double-click, but works for all apps)
            let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: clickPoint, mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .init() // Clear any modifier flags

            // First click
            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            // Second click
            event?.setIntegerValueField(.mouseEventClickState, value: 2)
            event?.type = .leftMouseDown
            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            debugLog("   Double-click sent")

        case .cmdClick:
            debugLog("   Simulating Cmd+click")

            // Simulate Cmd+click (open in new tab/window)
            let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: clickPoint, mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .maskCommand // Set Cmd modifier flag

            // Click down
            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            debugLog("   Cmd+click sent")

        case .rightClick:
            debugLog("   Simulating right-click")

            // Simulate right-click (context menu)
            let event = CGEvent(mouseEventSource: nil, mouseType: .rightMouseDown, mouseCursorPosition: clickPoint, mouseButton: .right)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .init() // Clear any modifier flags

            // Right click down
            event?.post(tap: .cghidEventTap)
            event?.type = .rightMouseUp
            event?.post(tap: .cghidEventTap)

            debugLog("   Right-click sent")
        }

        // Re-store the target app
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

        // Cmd+Alt+Ctrl+Shift+R - rescan (only when overlay visible)
        if event.keyCode == 15 && // R key
           event.modifierFlags.contains(.command) &&
           event.modifierFlags.contains(.option) &&
           event.modifierFlags.contains(.control) &&
           event.modifierFlags.contains(.shift) &&
           overlayController.isVisible {
            debugLog("🔄 Rescan hotkey pressed (Cmd+Alt+Ctrl+Shift+R)")
            overlayController.show(targetApp: overlayController.currentTargetApp)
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

        // Return key - click selected element with different modifiers
        if event.keyCode == 36 { // Return key
            let selectedResult = overlayController.results[overlayController.selectedIndex]

            if event.modifierFlags.contains(.command) {
                // Cmd+Return - Cmd+click (open in new tab/window)
                debugLog("⌨️ Cmd+Return pressed - Cmd+click on selected element")
                overlayController.onElementSelected?(selectedResult.element, .cmdClick, false)
                return nil
            } else if event.modifierFlags.contains(.option) {
                // Alt+Return - Right-click (context menu)
                debugLog("⌨️ Alt+Return pressed - Right-click on selected element")
                overlayController.onElementSelected?(selectedResult.element, .rightClick, false)
                return nil
            }
            // Normal Return without modifiers is handled by SwiftUI (selectElement)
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
                overlayController.onElementSelected?(result.element, .normal, keepOpen)
                return nil
            }
        }

        return event
    }
}
