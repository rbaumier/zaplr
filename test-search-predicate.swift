#!/usr/bin/env swift

import Cocoa
import ApplicationServices

// Test if AXUIElementsForSearchPredicate works on native apps (not just WebArea)

print("Testing AXSearchPredicate on Finder...")

// Get Finder
let finder = NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.finder" }
guard let finder = finder else {
    print("❌ Finder not running")
    exit(1)
}

let pid = finder.processIdentifier
let appElement = AXUIElementCreateApplication(pid)

// Get focused window
var focusedWindow: AnyObject?
let windowResult = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedWindow)

guard windowResult == .success, let window = focusedWindow else {
    print("❌ Could not get focused window")
    exit(1)
}

print("✅ Got Finder window")

// Try AXSearchPredicate on native window - WITHOUT SearchKey parameter
// Test 1: No AXSearchKey (get everything)
print("\n🧪 Test 1: No AXSearchKey (get all descendants)")
let query1: [String: Any] = [
    "AXDirection": "AXDirectionNext",
    "AXImmediateDescendantsOnly": false,
    "AXResultsLimit": -1,
    "AXVisibleOnly": true
]

var searchResults1: AnyObject?
let searchResult1 = AXUIElementCopyParameterizedAttributeValue(
    window as! AXUIElement,
    "AXUIElementsForSearchPredicate" as CFString,
    query1 as CFTypeRef,
    &searchResults1
)

if searchResult1 == .success, let elements = searchResults1 as? [AXUIElement] {
    print("✅ Found \(elements.count) elements in ONE call")

    for (i, element) in elements.prefix(10).enumerated() {
        var role: AnyObject?
        var title: AnyObject?
        var value: AnyObject?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
        AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &title)
        AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value)

        let roleStr = (role as? String) ?? "unknown"
        let titleStr = (title as? String) ?? ""
        let valueStr = (value as? String) ?? ""
        let label = titleStr.isEmpty ? valueStr : titleStr
        print("   [\(i+1)] \(roleStr) - \(label.isEmpty ? "(no label)" : label)")
    }
} else {
    print("❌ Failed with error: \(searchResult1.rawValue)")
}

// Test 2: With clickable roles as AXSearchKey
print("\n🧪 Test 2: With AXSearchKey (clickable roles)")
let clickableRoles = ["AXButton", "AXLink", "AXMenuItem", "AXPopUpButton",
                      "AXCheckBox", "AXRadioButton", "AXTextField", "AXTextArea",
                      "AXRow", "AXStaticText"]

let query2: [String: Any] = [
    "AXDirection": "AXDirectionNext",
    "AXImmediateDescendantsOnly": false,
    "AXResultsLimit": -1,
    "AXVisibleOnly": true,
    "AXSearchKey": clickableRoles
]

var searchResults2: AnyObject?
let searchResult2 = AXUIElementCopyParameterizedAttributeValue(
    window as! AXUIElement,
    "AXUIElementsForSearchPredicate" as CFString,
    query2 as CFTypeRef,
    &searchResults2
)

if searchResult2 == .success, let elements = searchResults2 as? [AXUIElement] {
    print("✅ Found \(elements.count) clickable elements in ONE call")
} else {
    print("❌ Failed with error: \(searchResult2.rawValue)")
}
