#!/usr/bin/env swift

import Cocoa
import ApplicationServices

// Activate Finder
let finder = NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }
finder?.activate(options: [.activateIgnoringOtherApps])

// Wait for Finder to activate
Thread.sleep(forTimeInterval: 1.0)

// Simulate the hotkey: Cmd+Alt+Ctrl+Shift+F
print("Simulating Cmd+Alt+Ctrl+Shift+F...")

let eventSource = CGEventSource(stateID: .hidSystemState)

// Key down for 'F' with modifiers
let keyDown = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x03, keyDown: true) // F key
keyDown?.flags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
keyDown?.post(tap: .cghidEventTap)

Thread.sleep(forTimeInterval: 0.1)

// Key up for 'F'
let keyUp = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x03, keyDown: false)
keyUp?.flags = [.maskCommand, .maskAlternate, .maskControl, .maskShift]
keyUp?.post(tap: .cghidEventTap)

print("Hotkey sent. Waiting for overlay to appear...")
Thread.sleep(forTimeInterval: 2.0)

// Test arrow keys
print("\nTesting Down arrow...")
let downKeyDown = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x7D, keyDown: true) // Down arrow
downKeyDown?.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: 0.05)
let downKeyUp = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x7D, keyDown: false)
downKeyUp?.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: 0.5)

print("Testing Right arrow...")
let rightKeyDown = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x7C, keyDown: true) // Right arrow
rightKeyDown?.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: 0.05)
let rightKeyUp = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x7C, keyDown: false)
rightKeyUp?.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: 0.5)

print("Testing Up arrow...")
let upKeyDown = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x7E, keyDown: true) // Up arrow
upKeyDown?.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: 0.05)
let upKeyUp = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x7E, keyDown: false)
upKeyUp?.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: 0.5)

print("Testing Left arrow...")
let leftKeyDown = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x7B, keyDown: true) // Left arrow
leftKeyDown?.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: 0.05)
let leftKeyUp = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x7B, keyDown: false)
leftKeyUp?.post(tap: .cghidEventTap)

print("\nArrow key tests complete. Check debug log for spatial navigation messages.")
Thread.sleep(forTimeInterval: 1.0)

// Close overlay with Escape
let escKeyDown = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x35, keyDown: true) // Escape
escKeyDown?.post(tap: .cghidEventTap)
Thread.sleep(forTimeInterval: 0.05)
let escKeyUp = CGEvent(keyboardEventSource: eventSource, virtualKey: 0x35, keyDown: false)
escKeyUp?.post(tap: .cghidEventTap)

print("Test complete!")
