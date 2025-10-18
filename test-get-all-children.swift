#!/usr/bin/env swift

import Cocoa
import ApplicationServices

// Test if we can batch-fetch all children at once

print("Testing batch children fetch on Finder...")

let finder = NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }
guard let finder = finder else {
    print("❌ Finder not running")
    exit(1)
}

let pid = finder.processIdentifier
let appElement = AXUIElementCreateApplication(pid)

var focusedWindow: AnyObject?
let windowResult = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedWindow)

guard windowResult == .success, let window = focusedWindow else {
    print("❌ Could not get focused window")
    exit(1)
}

print("✅ Got Finder window")

// Recursive traversal counter
var totalElements = 0
var totalTime: TimeInterval = 0

func traverse(_ element: AXUIElement, depth: Int = 0) {
    totalElements += 1
    
    // Get role
    var role: AnyObject?
    AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
    
    // Get children
    var children: AnyObject?
    let start = Date()
    AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children)
    totalTime += Date().timeIntervalSince(start)
    
    if let childArray = children as? [AXUIElement] {
        for child in childArray {
            traverse(child, depth: depth + 1)
        }
    }
}

print("\n🔄 Starting recursive traversal...")
let overallStart = Date()
traverse(window as! AXUIElement)
let overallTime = Date().timeIntervalSince(overallStart)

print("\n📊 RESULTS:")
print("   Total elements: \(totalElements)")
print("   Total time: \(Int(overallTime * 1000))ms")
print("   Time in getAttribute(children): \(Int(totalTime * 1000))ms")
print("   Avg per element: \(String(format: "%.2f", (overallTime / Double(totalElements)) * 1000))ms")
