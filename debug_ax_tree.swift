#!/usr/bin/env swift

import Foundation
import ApplicationServices
import AppKit

func getAttribute(element: AXUIElement, attribute: String) -> AnyObject? {
    var value: AnyObject?
    let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
    return result == .success ? value : nil
}

func dumpElement(_ element: AXUIElement, depth: Int = 0) {
    let indent = String(repeating: "  ", count: depth)

    guard let role = getAttribute(element: element, attribute: kAXRoleAttribute) as? String else {
        return
    }

    let title = getAttribute(element: element, attribute: kAXTitleAttribute) as? String ?? ""
    let desc = getAttribute(element: element, attribute: kAXDescriptionAttribute) as? String ?? ""
    let value = getAttribute(element: element, attribute: kAXValueAttribute) as? String ?? ""

    var info = "\(indent)[\(role)]"
    if !title.isEmpty { info += " title=\"\(title)\"" }
    if !desc.isEmpty { info += " desc=\"\(desc)\"" }
    if !value.isEmpty { info += " value=\"\(value)\"" }

    print(info)

    // Recursively dump children (limit depth to avoid infinite loops)
    if depth < 10 {
        if let children = getAttribute(element: element, attribute: kAXChildrenAttribute) as? [AXUIElement] {
            for child in children {
                dumpElement(child, depth: depth + 1)
            }
        }
    }
}

// Get frontmost app
guard let frontmostApp = NSWorkspace.shared.frontmostApplication else {
    print("No frontmost app")
    exit(1)
}

print("Frontmost app: \(frontmostApp.localizedName ?? "unknown") (PID: \(frontmostApp.processIdentifier))")
print("")

let pid = frontmostApp.processIdentifier
let appElement = AXUIElementCreateApplication(pid)

// Get focused window
var focusedWindowValue: AnyObject?
let result = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedWindowValue)

if result == .success, let focusedWindow = focusedWindowValue as! AXUIElement? {
    print("=== FOCUSED WINDOW HIERARCHY ===")
    dumpElement(focusedWindow)
} else {
    print("No focused window, dumping entire app:")
    dumpElement(appElement)
}
