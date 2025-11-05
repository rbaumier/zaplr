import Foundation
import Cocoa
import CoreGraphics

/// Executes test actions using CGEvent automation
class ActionExecutor {
    enum ExecutionError: Error, CustomStringConvertible {
        case accessibilityPermissionDenied
        case hotkeySimulationFailed
        case keyPressFailed(key: String)
        case typingFailed(text: String)
        case timeout(action: String)

        var description: String {
            switch self {
            case .accessibilityPermissionDenied:
                return "Accessibility permission required for automation"
            case .hotkeySimulationFailed:
                return "Failed to simulate hotkey press"
            case .keyPressFailed(let key):
                return "Failed to press key: \(key)"
            case .typingFailed(let text):
                return "Failed to type text: \(text)"
            case .timeout(let action):
                return "Timeout waiting for: \(action)"
            }
        }
    }

    /// Execute an action
    static func execute(_ action: Action) throws {
        print("  → \(action.description)")

        switch action {
        case .wait(let seconds):
            Thread.sleep(forTimeInterval: seconds)

        case .pressHotkey:
            try pressHotkey()

        case .typeQuery(let text):
            try typeText(text)

        case .pressKey(let key):
            try pressKey(key)

        case .selectElement(let title):
            // Selection happens via Return key after typing search
            try pressKey(.enter)

        case .verifyOverlayShown:
            try verifyOverlayIsVisible()

        case .verifyOverlayHidden:
            try verifyOverlayIsHidden()

        case .verifyElementCount, .verifySearchResults:
            // These are still checked by WALComparator
            break
        }
    }

    /// Press the global hotkey (Cmd+Alt+Ctrl+Shift+F)
    private static func pressHotkey() throws {
        // Check accessibility permission
        guard AXIsProcessTrusted() else {
            throw ExecutionError.accessibilityPermissionDenied
        }

        // Cmd+Alt+Ctrl+Shift+F
        let flags: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
        let keyCode: CGKeyCode = 3 // F key

        // Key down
        guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) else {
            throw ExecutionError.hotkeySimulationFailed
        }
        keyDown.flags = flags
        keyDown.post(tap: .cghidEventTap)

        // Small delay
        Thread.sleep(forTimeInterval: 0.05)

        // Key up
        guard let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else {
            throw ExecutionError.hotkeySimulationFailed
        }
        keyUp.flags = flags
        keyUp.post(tap: .cghidEventTap)

        // Wait for overlay to appear
        Thread.sleep(forTimeInterval: 0.3)
    }

    /// Type text character by character using AppleScript (more reliable for SwiftUI)
    private static func typeText(_ text: String) throws {
        guard AXIsProcessTrusted() else {
            throw ExecutionError.accessibilityPermissionDenied
        }

        // Use AppleScript keystroke which is more reliable for SwiftUI TextFields
        // Escape special characters for AppleScript
        let escapedText = text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let script = """
        tell application "System Events"
            keystroke "\(escapedText)"
        end tell
        """

        let process = Process()
        process.launchPath = "/usr/bin/osascript"
        process.arguments = ["-e", script]

        let pipe = Pipe()
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()

            if process.terminationStatus != 0 {
                let errorData = pipe.fileHandleForReading.readDataToEndOfFile()
                let errorMessage = String(data: errorData, encoding: .utf8) ?? "Unknown error"
                print("  ⚠️ AppleScript error: \(errorMessage)")
                throw ExecutionError.typingFailed(text: text)
            }

            // Small delay after typing
            Thread.sleep(forTimeInterval: 0.1)
        } catch {
            throw ExecutionError.typingFailed(text: text)
        }
    }

    /// Press a specific key
    private static func pressKey(_ key: Action.Key) throws {
        guard AXIsProcessTrusted() else {
            throw ExecutionError.accessibilityPermissionDenied
        }

        let (keyCode, flags) = getKeyCodeAndFlags(for: key)

        // Key down
        guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) else {
            throw ExecutionError.keyPressFailed(key: key.rawValue)
        }
        keyDown.flags = flags
        keyDown.post(tap: .cghidEventTap)

        Thread.sleep(forTimeInterval: 0.05)

        // Key up
        guard let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else {
            throw ExecutionError.keyPressFailed(key: key.rawValue)
        }
        keyUp.flags = flags
        keyUp.post(tap: .cghidEventTap)

        Thread.sleep(forTimeInterval: 0.1)
    }

    /// Map Action.Key to CGKeyCode and modifier flags
    private static func getKeyCodeAndFlags(for key: Action.Key) -> (CGKeyCode, CGEventFlags) {
        switch key {
        case .enter:
            return (36, []) // Return key
        case .escape:
            return (53, []) // Escape key
        case .arrowUp:
            return (126, []) // Up arrow
        case .arrowDown:
            return (125, []) // Down arrow
        case .arrowLeft:
            return (123, []) // Left arrow
        case .arrowRight:
            return (124, []) // Right arrow
        case .cmdR:
            return (15, .maskCommand) // Cmd+R (R key is 15)
        }
    }

    /// Check if accessibility permissions are granted
    static func checkAccessibilityPermissions() -> Bool {
        return AXIsProcessTrusted()
    }

    /// Print instructions for granting accessibility permissions
    static func printAccessibilityInstructions() {
        print("""

        ⚠️  Accessibility Permission Required

        To run automated tests, you need to grant accessibility permissions:

        1. Open System Preferences → Privacy & Security → Accessibility
        2. Click the lock to make changes
        3. Add Terminal (or your terminal app)
        4. Enable the checkbox
        5. Restart this test

        """)
    }

    /// Verify that Zaplr overlay window is visible using Accessibility API
    private static func verifyOverlayIsVisible() throws {
        let zaplrApp = getZaplrApplication()
        guard let zaplrApp = zaplrApp else {
            throw ExecutionError.timeout(action: "find Zaplr app")
        }

        var windows: CFArray?
        let result = AXUIElementCopyAttributeValue(zaplrApp, kAXWindowsAttribute as CFString, &windows)
        guard result == .success, let windowList = windows as? [AXUIElement] else {
            throw ExecutionError.timeout(action: "get Zaplr windows")
        }

        // Check if any window is visible
        var foundVisibleWindow = false
        for window in windowList {
            var visible: CFTypeRef?
            let visResult = AXUIElementCopyAttributeValue(window, "AXFrame" as CFString, &visible)
            if visResult == .success {
                foundVisibleWindow = true
                break
            }
        }

        if !foundVisibleWindow {
            throw ExecutionError.timeout(action: "overlay window not visible")
        }

        print("  ✅ Overlay window IS visible")
    }

    /// Verify that Zaplr overlay window is hidden using Accessibility API
    private static func verifyOverlayIsHidden() throws {
        let zaplrApp = getZaplrApplication()
        guard let zaplrApp = zaplrApp else {
            // If app not found, overlay is definitely hidden
            print("  ✅ Overlay window IS hidden (app not found)")
            return
        }

        var windows: CFArray?
        let result = AXUIElementCopyAttributeValue(zaplrApp, kAXWindowsAttribute as CFString, &windows)

        if result != .success || (windows as? [AXUIElement])?.isEmpty ?? true {
            print("  ✅ Overlay window IS hidden (no windows)")
            return
        }

        // If windows exist, check they're not visible
        if let windowList = windows as? [AXUIElement], !windowList.isEmpty {
            throw ExecutionError.timeout(action: "overlay window still visible - found \(windowList.count) window(s)")
        }

        print("  ✅ Overlay window IS hidden")
    }

    /// Get Zaplr application AXUIElement
    private static func getZaplrApplication() -> AXUIElement? {
        let runningApps = NSWorkspace.shared.runningApplications
        guard let zaplrApp = runningApps.first(where: { $0.bundleIdentifier == "com.rbaumier.Zaplr" }) else {
            return nil
        }

        return AXUIElementCreateApplication(zaplrApp.processIdentifier)
    }
}
