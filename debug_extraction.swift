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

func createUIElement(from axElement: AXUIElement) -> (role: String, title: String, hasPosition: Bool, hasSize: Bool)? {
    guard let role = getAttribute(element: axElement, attribute: kAXRoleAttribute) as? String else {
        return nil
    }

    // Try to get title, description, or value
    var title = ""
    if let titleStr = getAttribute(element: axElement, attribute: kAXTitleAttribute) as? String, !titleStr.isEmpty {
        title = titleStr
    } else if let descStr = getAttribute(element: axElement, attribute: kAXDescriptionAttribute) as? String, !descStr.isEmpty {
        title = descStr
    } else if let valueStr = getAttribute(element: axElement, attribute: kAXValueAttribute) as? String, !valueStr.isEmpty {
        title = valueStr
    }

    let hasPosition = getAttribute(element: axElement, attribute: kAXPositionAttribute) != nil
    let hasSize = getAttribute(element: axElement, attribute: kAXSizeAttribute) != nil

    return (role: role, title: title, hasPosition: hasPosition, hasSize: hasSize)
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

func extractWebAreaElements(from webArea: AXUIElement) -> Int {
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

    var multiSearchQuery = query
    multiSearchQuery["AXSearchKey"] = searchKeys

    if let rawElements = getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: multiSearchQuery as CFTypeRef) as? [AXUIElement] {
        print("\n📦 Got \(rawElements.count) raw elements from search predicate")

        var validCount = 0
        var emptyTitleCount = 0
        var noPositionCount = 0
        var noSizeCount = 0

        for (index, element) in rawElements.prefix(20).enumerated() {
            if let info = createUIElement(from: element) {
                if info.title.isEmpty {
                    emptyTitleCount += 1
                    print("  [\(index)] [\(info.role)] - EMPTY TITLE (pos: \(info.hasPosition), size: \(info.hasSize))")
                } else if !info.hasPosition {
                    noPositionCount += 1
                    print("  [\(index)] [\(info.role)] \"\(info.title)\" - NO POSITION")
                } else if !info.hasSize {
                    noSizeCount += 1
                    print("  [\(index)] [\(info.role)] \"\(info.title)\" - NO SIZE")
                } else {
                    validCount += 1
                    print("  [\(index)] [\(info.role)] \"\(info.title)\" ✅")
                }
            }
        }

        print("\n📊 Summary:")
        print("  Total raw elements: \(rawElements.count)")
        print("  Valid elements (first 20): \(validCount)")
        print("  Empty title: \(emptyTitleCount)")
        print("  No position: \(noPositionCount)")
        print("  No size: \(noSizeCount)")

        return rawElements.count
    }

    return 0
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

print("Found \(webAreas.count) WebArea(s)\n")

for (index, webArea) in webAreas.enumerated() {
    let title = getAttribute(element: webArea, attribute: kAXTitleAttribute) as? String ?? "(no title)"
    print("=== WebArea \(index + 1): \(title) ===")
    _ = extractWebAreaElements(from: webArea)
}
