#!/usr/bin/env swift

import Foundation
import AppKit
import Carbon

// Script to automate testing of ZAPLR focus behavior
// This will:
// 1. Launch ZAPLR if not running
// 2. Simulate the hotkey (Cmd+Alt+Ctrl+Shift+F)
// 3. Check if the window has focus
// 4. Report results

print("🔬 ZAPLR Focus Automation Test")
print("================================\n")

// Function to simulate key press
func simulateHotkey() {
    print("⌨️  Simulating hotkey: Cmd+Alt+Ctrl+Shift+F")

    let keyCode = CGKeyCode(3) // F key
    let flags: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]

    // Key down
    if let keyDownEvent = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) {
        keyDownEvent.flags = flags
        keyDownEvent.post(tap: .cghidEventTap)
    }

    // Small delay
    usleep(50000) // 50ms

    // Key up
    if let keyUpEvent = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) {
        keyUpEvent.flags = flags
        keyUpEvent.post(tap: .cghidEventTap)
    }

    print("✅ Hotkey simulated")
}

// Function to check if ZAPLR is running
func isZaplrRunning() -> Bool {
    let runningApps = NSWorkspace.shared.runningApplications
    return runningApps.contains { $0.bundleIdentifier == "com.rbaumier.Zaplr" }
}

// Function to launch ZAPLR
func launchZaplr() {
    print("🚀 Launching ZAPLR...")
    let appPath = "/Applications/ZAPLR.app"

    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = false // Don't activate on launch

    NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: appPath),
                                     configuration: configuration) { app, error in
        if let error = error {
            print("❌ Failed to launch: \(error)")
        } else {
            print("✅ ZAPLR launched")
        }
    }

    // Wait for app to start
    sleep(2)
}

// Function to find ZAPLR window
func findZaplrWindow() -> AXUIElement? {
    guard let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == "com.rbaumier.Zaplr" }) else {
        return nil
    }

    let appElement = AXUIElementCreateApplication(app.processIdentifier)

    var windowsRef: CFTypeRef?
    let result = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef)

    if result == .success, let windows = windowsRef as? [AXUIElement], !windows.isEmpty {
        return windows[0]
    }

    return nil
}

// Function to check window focus
func checkWindowFocus(window: AXUIElement) -> (isFocused: Bool, isFocusable: Bool) {
    var focusedRef: CFTypeRef?
    var focusableRef: CFTypeRef?

    AXUIElementCopyAttributeValue(window, kAXFocusedAttribute as CFString, &focusedRef)
    AXUIElementCopyAttributeValue(window, "AXMain" as CFString, &focusableRef)

    let isFocused = (focusedRef as? Bool) ?? false
    let isFocusable = (focusableRef as? Bool) ?? false

    return (isFocused, isFocusable)
}

// Function to check text field focus
func checkTextFieldFocus(window: AXUIElement) -> Bool {
    var focusedElementRef: CFTypeRef?
    let app = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == "com.rbaumier.Zaplr" })!
    let appElement = AXUIElementCreateApplication(app.processIdentifier)

    let result = AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedElementRef)

    if result == .success, let focusedElement = focusedElementRef {
        var roleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(focusedElement as! AXUIElement, kAXRoleAttribute as CFString, &roleRef)

        if let role = roleRef as? String {
            print("   Focused element role: \(role)")
            return role == kAXTextFieldRole
        }
    }

    return false
}

// Main test function
func runTest() -> Bool {
    print("\n📋 Test Steps:")
    print("1. Ensure ZAPLR is running")
    print("2. Simulate hotkey")
    print("3. Wait for overlay to appear")
    print("4. Check focus state\n")

    // Step 1: Launch if needed
    if !isZaplrRunning() {
        launchZaplr()
    } else {
        print("✅ ZAPLR already running")
    }

    // Clear logs
    try? "".write(toFile: "/tmp/zaplr-debug.log", atomically: true, encoding: .utf8)
    print("🗑️  Debug log cleared\n")

    // Step 2: Simulate hotkey
    sleep(1)
    simulateHotkey()

    // Step 3: Wait for overlay
    print("⏳ Waiting 500ms for overlay to appear...")
    usleep(500000)

    // Step 4: Check focus
    print("\n🔍 Checking focus state...")

    guard let window = findZaplrWindow() else {
        print("❌ FAILED: Could not find ZAPLR window")
        return false
    }

    let (isFocused, isFocusable) = checkWindowFocus(window: window)
    print("   Window isFocused: \(isFocused)")
    print("   Window isFocusable: \(isFocusable)")

    let textFieldHasFocus = checkTextFieldFocus(window: window)
    print("   TextField has focus: \(textFieldHasFocus)")

    // Check logs for activation
    if let logs = try? String(contentsOfFile: "/tmp/zaplr-debug.log") {
        let hasActivation = logs.contains("🎯 Zaplr activated")
        let hasKeyWindow = logs.contains("🪟 Window made key")
        let hasFocus = logs.contains("⌨️ Focus set")

        print("\n📝 Log analysis:")
        print("   Has activation log: \(hasActivation)")
        print("   Has key window log: \(hasKeyWindow)")
        print("   Has focus log: \(hasFocus)")

        // Print relevant log lines
        let relevantLines = logs.components(separatedBy: "\n").filter { line in
            line.contains("🎯") || line.contains("🪟") || line.contains("⌨️") || line.contains("isKeyWindow")
        }

        if !relevantLines.isEmpty {
            print("\n📄 Relevant log entries:")
            for line in relevantLines {
                print("   \(line)")
            }
        }
    }

    let testPassed = isFocused && textFieldHasFocus
    print("\n" + String(repeating: "=", count: 50))
    if testPassed {
        print("✅ TEST PASSED: Window and text field have focus")
    } else {
        print("❌ TEST FAILED: Focus not working properly")
        print("   Window focused: \(isFocused)")
        print("   TextField focused: \(textFieldHasFocus)")
    }
    print(String(repeating: "=", count: 50))

    return testPassed
}

// Run the test
let success = runTest()
exit(success ? 0 : 1)
