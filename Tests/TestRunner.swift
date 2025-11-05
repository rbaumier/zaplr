#!/usr/bin/env swift

import Foundation
import Cocoa
import CoreGraphics

// Include all the test infrastructure files
// Note: In a real setup, these would be compiled together or use proper modules

print("""
================================================================================
                    Zaplr Automated Test Runner
================================================================================
""")

// Check command line arguments
guard CommandLine.arguments.count >= 2 else {
    print("""
Usage: swift TestRunner.swift <scenario_file> [--app-path PATH]

Arguments:
  scenario_file    Path to .scenario file to execute
  --app-path       Optional: Path to Zaplr.app (default: /Applications/Zaplr.app)

Example:
  swift TestRunner.swift scenarios/basic_flow.scenario

""")
    exit(1)
}

let scenarioPath = CommandLine.arguments[1]
var appPath = "/Applications/Zaplr.app"

// Parse optional arguments
if CommandLine.arguments.count > 2 {
    for i in 2..<CommandLine.arguments.count {
        if CommandLine.arguments[i] == "--app-path" && i + 1 < CommandLine.arguments.count {
            appPath = CommandLine.arguments[i + 1]
        }
    }
}

let walPath = "/tmp/zaplr-events.jsonl"

print("📋 Scenario: \(scenarioPath)")
print("📱 App: \(appPath)")
print("📝 Event Log: \(walPath)")
print("")

// Step 1: Check accessibility permissions
print("🔐 Checking accessibility permissions...")
guard AXIsProcessTrusted() else {
    print("""

    ❌ Accessibility permissions required!

    To run automated tests, grant accessibility permissions:

    1. Open: System Settings → Privacy & Security → Accessibility
    2. Click the lock to make changes
    3. Add your terminal app (Terminal.app, iTerm.app, etc.)
    4. Enable the checkbox
    5. Restart this test

    """)
    exit(1)
}
print("✅ Accessibility permissions granted")
print("")

// Step 2: Verify Zaplr.app exists
guard FileManager.default.fileExists(atPath: appPath) else {
    print("❌ Zaplr.app not found at: \(appPath)")
    print("   Use --app-path to specify location")
    exit(1)
}
print("✅ Zaplr.app found")
print("")

// Step 3: Load and parse scenario
print("📖 Loading scenario...")
// For this standalone version, we'll do basic parsing inline
guard let scenarioContents = try? String(contentsOfFile: scenarioPath, encoding: .utf8) else {
    print("❌ Failed to read scenario file: \(scenarioPath)")
    exit(1)
}

struct SimpleScenario {
    let name: String
    let description: String
    let lines: [String]
}

var name = "Unnamed Test"
var description = "No description"
var actionLines: [String] = []

for line in scenarioContents.split(separator: "\n") {
    let trimmed = line.trimmingCharacters(in: .whitespaces)
    if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }

    if trimmed.hasPrefix("name:") {
        name = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
    } else if trimmed.hasPrefix("description:") {
        description = String(trimmed.dropFirst(12)).trimmingCharacters(in: .whitespaces)
    } else {
        actionLines.append(String(trimmed))
    }
}

let scenario = SimpleScenario(name: name, description: description, lines: actionLines)

print("✅ Scenario loaded: \(scenario.name)")
print("   \(scenario.description)")
print("   \(scenario.lines.count) actions to execute")
print("")

// Step 4: Kill existing Zaplr instances
print("🔄 Stopping existing Zaplr instances...")
let killTask = Process()
killTask.launchPath = "/usr/bin/killall"
killTask.arguments = ["-9", "Zaplr"]
try? killTask.run()
killTask.waitUntilExit()
Thread.sleep(forTimeInterval: 1.0)
print("✅ Ready for fresh start")
print("")

// Step 5: Clear event log
print("🗑️  Clearing old event log...")
try? FileManager.default.removeItem(atPath: walPath)
print("✅ Event log cleared")
print("")

// Step 6: Launch Zaplr in test mode
print("🚀 Launching Zaplr in test mode...")
let env = ProcessInfo.processInfo.environment
var launchEnv = env
launchEnv["Zaplr_TEST_MODE"] = "1"

let task = Process()
task.launchPath = "\(appPath)/Contents/MacOS/Zaplr"
task.arguments = ["-isTesting"]
task.environment = launchEnv

// Redirect output to log file
let stdoutPipe = Pipe()
let stderrPipe = Pipe()
task.standardOutput = stdoutPipe
task.standardError = stderrPipe

try task.run()
print("✅ Zaplr started (PID: \(task.processIdentifier))")
print("")

// Wait for app to initialize
Thread.sleep(forTimeInterval: 2.0)

// Step 7: Execute scenario actions
print("▶️  Executing scenario actions...")
print(String(repeating: "─", count: 80))

for (index, actionLine) in scenario.lines.enumerated() {
    print("\(index + 1). \(actionLine)")

    // Parse and execute action
    let parts = actionLine.split(separator: " ", maxSplits: 1)
    guard let command = parts.first?.lowercased() else { continue }

    do {
        switch command {
        case "open_browser":
            if parts.count > 1 {
                let filename = String(parts[1])
                let testDir = FileManager.default.currentDirectoryPath
                let htmlPath = "\(testDir)/\(filename)"

                if FileManager.default.fileExists(atPath: htmlPath) {
                    let openTask = Process()
                    openTask.launchPath = "/usr/bin/open"
                    openTask.arguments = [htmlPath]
                    try openTask.run()
                    print("   → Opened \(filename) in browser")
                } else {
                    print("   ⚠️  File not found: \(htmlPath)")
                }
            }

        case "wait":
            if let seconds = Double(parts.count > 1 ? String(parts[1]) : "1.0") {
                Thread.sleep(forTimeInterval: seconds)
            }

        case "hotkey":
            try simulateHotkey()

        case "type":
            if parts.count > 1 {
                try simulateTyping(String(parts[1]))
            }

        case "press":
            if parts.count > 1 {
                try simulateKeyPress(String(parts[1]))
            }

        case "verify_overlay_shown":
            // Verify overlay is actually visible via Accessibility API
            try verifyOverlayVisible()

        case "verify_overlay_hidden":
            // Verify overlay is actually hidden via Accessibility API
            try verifyOverlayHidden()

        case "verify_element_count", "verify_results":
            // These are still checked by WALComparator
            print("   → Will verify via WAL")

        default:
            print("   ⚠️  Unknown action: \(command)")
        }
    } catch {
        print("   ❌ Error: \(error)")
        task.terminate()
        exit(1)
    }
}

print(String(repeating: "─", count: 80))
print("")

// Step 8: Wait a bit for final events to be logged
print("⏳ Waiting for event log to settle...")
Thread.sleep(forTimeInterval: 1.0)
print("")

// Step 9: Stop Zaplr
print("🛑 Stopping Zaplr...")
task.terminate()
task.waitUntilExit()
print("✅ Zaplr stopped")
print("")

// Step 10: Verify event log exists
print("🔍 Verifying event log...")
guard FileManager.default.fileExists(atPath: walPath) else {
    print("❌ Event log not found at: \(walPath)")
    print("   Make sure event logging is working in Zaplr")
    exit(1)
}

guard let walContents = try? String(contentsOfFile: walPath, encoding: .utf8) else {
    print("❌ Failed to read event log")
    exit(1)
}

let eventLines = walContents.split(separator: "\n")
print("✅ Event log contains \(eventLines.count) events")
print("")

// Parse all events into structured data
var events: [[String: Any]] = []
for line in eventLines {
    if let data = line.data(using: .utf8),
       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
        events.append(json)
    }
}

// Step 11: Display events
print("📊 Events logged:")
print(String(repeating: "─", count: 80))
for (index, event) in events.enumerated() {
    if let eventName = event["event"] as? String,
       let timestamp = event["timestamp"] as? String {
        print("\(index + 1). [\(eventName)] at \(timestamp)")
    }
}
print(String(repeating: "─", count: 80))
print("")

// Step 12: Run verifications
print("🔍 Running verification checks...")
var verificationsPassed = 0
var verificationsFailed = 0

for (index, line) in scenario.lines.enumerated() {
    let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
    guard parts.count > 0 else { continue }

    let command = parts[0]

    switch command {
    case "verify_overlay_shown":
        let expectedCount = parts.count > 1 ? Int(parts[1]) : nil
        if verifyOverlayShown(events: events, expectedCount: expectedCount) {
            print("  ✅ verify_overlay_shown")
            verificationsPassed += 1
        } else {
            print("  ❌ verify_overlay_shown - overlay_shown event not found or element count mismatch")
            verificationsFailed += 1
        }

    case "verify_overlay_hidden":
        if verifyOverlayHidden(events: events) {
            print("  ✅ verify_overlay_hidden")
            verificationsPassed += 1
        } else {
            print("  ❌ verify_overlay_hidden - overlay_hidden event not found")
            verificationsFailed += 1
        }

    case "verify_element_count":
        if parts.count > 1, let expectedCount = Int(parts[1]) {
            if verifyElementCount(events: events, expectedCount: expectedCount) {
                print("  ✅ verify_element_count \(expectedCount)")
                verificationsPassed += 1
            } else {
                print("  ❌ verify_element_count \(expectedCount) - extraction_completed event missing or count mismatch")
                verificationsFailed += 1
            }
        }

    case "verify_results":
        if parts.count > 1, let expectedCount = Int(parts[1]) {
            if verifySearchResults(events: events, expectedCount: expectedCount) {
                print("  ✅ verify_results \(expectedCount)")
                verificationsPassed += 1
            } else {
                print("  ❌ verify_results \(expectedCount) - search_query_changed event missing or results count too low")
                verificationsFailed += 1
            }
        }

    default:
        break
    }
}

print("")

// Step 13: Summary
if verificationsFailed > 0 {
    print("❌ Test FAILED!")
    print("   Passed: \(verificationsPassed)")
    print("   Failed: \(verificationsFailed)")
    print("")
    exit(1)
} else if verificationsPassed > 0 {
    print("✅ All verifications passed! (\(verificationsPassed)/\(verificationsPassed))")
    print("")
} else {
    print("⚠️  No verifications run (tests executed but no assertions checked)")
    print("")
}

print("Next steps:")
print("  - Review events above")
print("  - Check full log: cat \(walPath) | jq")
print("")

// Helper functions for automation
func simulateHotkey() throws {
    let flags: CGEventFlags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
    let keyCode: CGKeyCode = 3 // F key

    guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) else {
        throw NSError(domain: "TestRunner", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create hotkey event"])
    }
    keyDown.flags = flags
    keyDown.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.05)

    guard let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else {
        throw NSError(domain: "TestRunner", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create hotkey event"])
    }
    keyUp.flags = flags
    keyUp.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.3)
}

func simulateTyping(_ text: String) throws {
    // Use AppleScript keystroke for better SwiftUI compatibility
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

    try process.run()
    process.waitUntilExit()

    if process.terminationStatus != 0 {
        throw NSError(domain: "TestRunner", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to type text via AppleScript"])
    }

    Thread.sleep(forTimeInterval: 0.1)
}

func simulateKeyPress(_ key: String) throws {
    let keyCode: CGKeyCode
    let flags: CGEventFlags

    switch key {
    case "Return":
        keyCode = 36
        flags = []
    case "Escape":
        keyCode = 53
        flags = []
    case "Up":
        keyCode = 126
        flags = []
    case "Down":
        keyCode = 125
        flags = []
    case "Left":
        keyCode = 123
        flags = []
    case "Right":
        keyCode = 124
        flags = []
    case "Cmd+R":
        keyCode = 15
        flags = .maskCommand
    default:
        throw NSError(domain: "TestRunner", code: 3, userInfo: [NSLocalizedDescriptionKey: "Unknown key: \(key)"])
    }

    guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) else {
        throw NSError(domain: "TestRunner", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to press key"])
    }
    keyDown.flags = flags
    keyDown.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.05)

    guard let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else {
        throw NSError(domain: "TestRunner", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to press key"])
    }
    keyUp.flags = flags
    keyUp.post(tap: .cghidEventTap)
    Thread.sleep(forTimeInterval: 0.1)
}

/// Verify Zaplr overlay window is visible using Accessibility API
func verifyOverlayVisible() throws {
    guard let zaplrApp = getZaplrApp() else {
        throw NSError(domain: "TestRunner", code: 4, userInfo: [NSLocalizedDescriptionKey: "Zaplr app not found"])
    }

    var windows: CFTypeRef?
    let result = AXUIElementCopyAttributeValue(zaplrApp, kAXWindowsAttribute as CFString, &windows)
    guard result == .success, let windowList = windows as? [AXUIElement], !windowList.isEmpty else {
        throw NSError(domain: "TestRunner", code: 4, userInfo: [NSLocalizedDescriptionKey: "No overlay windows found"])
    }

    print("   ✅ Overlay window IS visible (\(windowList.count) window(s))")
}

/// Verify Zaplr overlay window is hidden using Accessibility API
func verifyOverlayHidden() throws {
    guard let zaplrApp = getZaplrApp() else {
        // If app not found, that's a CRASH - test should FAIL
        throw NSError(domain: "TestRunner", code: 5, userInfo: [NSLocalizedDescriptionKey: "❌ App CRASHED - Zaplr is not running"])
    }

    var windows: CFTypeRef?
    let result = AXUIElementCopyAttributeValue(zaplrApp, kAXWindowsAttribute as CFString, &windows)

    if result == .success, let windowList = windows as? [AXUIElement], !windowList.isEmpty {
        var visibleElements: [String] = []

        for window in windowList {
            // Check for search_input_window
            var identifier: CFTypeRef?
            AXUIElementCopyAttributeValue(window, kAXIdentifierAttribute as CFString, &identifier)
            let identifierStr = identifier as? String ?? ""

            if identifierStr == "search_input_window" || identifierStr == "highlight_window" {
                // Check the accessibility value attribute
                var value: CFTypeRef?
                AXUIElementCopyAttributeValue(window, kAXValueAttribute as CFString, &value)
                let valueStr = value as? String ?? ""

                if valueStr == "true" {
                    visibleElements.append("\(identifierStr) has value='true' (should be 'false' or hidden)")
                }
            }
        }

        if !visibleElements.isEmpty {
            print("   🔍 Found visible elements:")
            for desc in visibleElements {
                print("      \(desc)")
            }
            throw NSError(domain: "TestRunner", code: 4, userInfo: [NSLocalizedDescriptionKey: "Overlay or highlights STILL VISIBLE - found \(visibleElements.count) element(s) with visibility='true'"])
        }
    }

    print("   ✅ Overlay IS hidden")
}

/// Get Zaplr application AXUIElement
func getZaplrApp() -> AXUIElement? {
    let runningApps = NSWorkspace.shared.runningApplications
    guard let zaplrApp = runningApps.first(where: { $0.bundleIdentifier == "com.rbaumier.Zaplr" }) else {
        return nil
    }
    return AXUIElementCreateApplication(zaplrApp.processIdentifier)
}

// Verification functions
func verifyOverlayShown(events: [[String: Any]], expectedCount: Int?) -> Bool {
    for event in events {
        if let eventName = event["event"] as? String, eventName == "overlay_shown" {
            if let expectedCount = expectedCount {
                if let elementsCount = event["elements_count"] as? Int {
                    return elementsCount >= expectedCount
                }
                return false
            }
            return true
        }
    }
    return false
}

func verifyOverlayHidden(events: [[String: Any]]) -> Bool {
    for event in events {
        if let eventName = event["event"] as? String, eventName == "overlay_hidden" {
            return true
        }
    }
    return false
}

func verifyElementCount(events: [[String: Any]], expectedCount: Int) -> Bool {
    for event in events {
        if let eventName = event["event"] as? String, eventName == "extraction_completed" {
            if let elementsCount = event["elements_count"] as? Int {
                return elementsCount >= expectedCount
            }
        }
    }
    return false
}

func verifySearchResults(events: [[String: Any]], expectedCount: Int) -> Bool {
    for event in events {
        if let eventName = event["event"] as? String, eventName == "search_query_changed" {
            if let resultsCount = event["results_count"] as? Int, resultsCount >= expectedCount {
                return true
            }
        }
    }
    return false
}
