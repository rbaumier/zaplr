#!/usr/bin/env swift

import Foundation
import ApplicationServices
import AppKit

func getAttribute(element: AXUIElement, attribute: String) -> AnyObject? {
    var value: AnyObject?
    let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
    return result == .success ? value : nil
}

func getParameterizedAttribute(element: AXUIElement, attribute: String, parameter: CFTypeRef) -> AnyObject? {
    var value: AnyObject?
    let result = AXUIElementCopyParameterizedAttributeValue(element, attribute as CFString, parameter, &value)
    return result == .success ? value : nil
}

func findWebAreas(_ element: AXUIElement, found: inout [AXUIElement]) {
    guard let role = getAttribute(element: element, attribute: kAXRoleAttribute) as? String else {
        return
    }

    if role == "AXWebArea" {
        found.append(element)
    }

    if let children = getAttribute(element: element, attribute: kAXChildrenAttribute) as? [AXUIElement] {
        for child in children {
            findWebAreas(child, found: &found)
        }
    }
}

func testSearchPredicate(webArea: AXUIElement) {
    print("\n=== Testing Search Predicate ===")

    let query: [String: Any] = [
        "AXDirection": "AXDirectionNext",
        "AXImmediateDescendantsOnly": false,
        "AXResultsLimit": -1,
        "AXVisibleOnly": true
    ]

    let searchKeys = [
        "AXButtonSearchKey",
        "AXCheckBoxSearchKey",
        "AXControlSearchKey",
        "AXGraphicSearchKey",
        "AXLinkSearchKey",
        "AXRadioGroupSearchKey",
        "AXTextFieldSearchKey"
    ]

    // Try multi-key search
    var multiSearchQuery = query
    multiSearchQuery["AXSearchKey"] = searchKeys

    print("Testing multi-key search...")
    if let rawElements = getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: multiSearchQuery as CFTypeRef) as? [AXUIElement] {
        print("✅ Multi-key search returned \(rawElements.count) elements")
        for (index, element) in rawElements.prefix(10).enumerated() {
            let role = getAttribute(element: element, attribute: kAXRoleAttribute) as? String ?? "unknown"
            let title = getAttribute(element: element, attribute: kAXTitleAttribute) as? String ?? ""
            let desc = getAttribute(element: element, attribute: kAXDescriptionAttribute) as? String ?? ""
            let value = getAttribute(element: element, attribute: kAXValueAttribute) as? String ?? ""

            var info = "  [\(role)]"
            if !title.isEmpty { info += " title=\"\(title)\"" }
            if !desc.isEmpty { info += " desc=\"\(desc)\"" }
            if !value.isEmpty { info += " value=\"\(value)\"" }
            print(info)
        }
    } else {
        print("❌ Multi-key search failed")
    }

    // Try single-key searches
    print("\nTesting single-key searches...")
    for searchKey in searchKeys {
        var singleSearchQuery = query
        singleSearchQuery["AXSearchKey"] = searchKey

        if let rawElements = getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: singleSearchQuery as CFTypeRef) as? [AXUIElement] {
            if rawElements.count > 0 {
                print("✅ \(searchKey): \(rawElements.count) elements")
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

let pid = frontmostApp.processIdentifier
let appElement = AXUIElementCreateApplication(pid)

// Get focused window
var focusedWindowValue: AnyObject?
let result = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedWindowValue)

guard result == .success, let focusedWindow = focusedWindowValue as! AXUIElement? else {
    print("No focused window")
    exit(1)
}

// Find all WebAreas
var webAreas: [AXUIElement] = []
findWebAreas(focusedWindow, found: &webAreas)

print("Found \(webAreas.count) WebArea(s)")

for (index, webArea) in webAreas.enumerated() {
    let title = getAttribute(element: webArea, attribute: kAXTitleAttribute) as? String ?? "(no title)"
    print("\nWebArea \(index + 1): \(title)")
    testSearchPredicate(webArea: webArea)
}
