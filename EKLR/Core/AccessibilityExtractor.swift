import Foundation
import ApplicationServices
import Combine
import AppKit

class AccessibilityExtractor {
    private var cache: [String: CachedElements] = [:]
    private let cacheTimeout: TimeInterval = 5.0

    struct CachedElements {
        let elements: [UIElement]
        let timestamp: Date
        let windowID: String
    }

    func checkAccessibilityPermission() -> Bool {
        return AXIsProcessTrusted()
    }

    func extractElements(timeout: TimeInterval = 0.2) async -> Result<[UIElement], AccessibilityError> {
        guard checkAccessibilityPermission() else {
            return .failure(.permissionDenied)
        }

        guard let focusedApp = NSWorkspace.shared.frontmostApplication else {
            return .failure(.noFocusedApp)
        }

        let pid = focusedApp.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)

        return await withTaskGroup(of: [UIElement].self) { group in
            group.addTask {
                await self.extractElementsRecursive(from: appElement, timeout: timeout)
            }

            var allElements: [UIElement] = []
            for await elements in group {
                allElements.append(contentsOf: elements)
            }

            return .success(allElements)
        }
    }

    private func extractElementsRecursive(from element: AXUIElement, timeout: TimeInterval) async -> [UIElement] {
        let startTime = Date()
        var elements: [UIElement] = []

        // Get role
        guard let role = getAttribute(element: element, attribute: kAXRoleAttribute) as? String else {
            return []
        }

        // Check if element is clickable
        let clickableRoles = ["AXButton", "AXLink", "AXMenuItem", "AXPopUpButton",
                              "AXCheckBox", "AXRadioButton", "AXTextField", "AXTextArea"]

        if clickableRoles.contains(role) {
            if let title = getAttribute(element: element, attribute: kAXTitleAttribute) as? String {
                var point = CGPoint.zero
                var rectSize = CGSize.zero

                if let position = getAttribute(element: element, attribute: kAXPositionAttribute) {
                    AXValueGetValue(position as! AXValue, .cgPoint, &point)
                }

                if let size = getAttribute(element: element, attribute: kAXSizeAttribute) {
                    AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
                }

                let frame = CGRect(origin: point, size: rectSize)

                if !title.isEmpty {
                    elements.append(UIElement(title: title, role: role, frame: frame, axElement: element))
                }
            }
        }

        // Check timeout
        if Date().timeIntervalSince(startTime) > timeout {
            return elements
        }

        // Recursively get children
        if let children = getAttribute(element: element, attribute: kAXChildrenAttribute) as? [AXUIElement] {
            for child in children {
                if Date().timeIntervalSince(startTime) > timeout {
                    break
                }
                elements.append(contentsOf: await extractElementsRecursive(from: child, timeout: timeout - Date().timeIntervalSince(startTime)))
            }
        }

        return elements
    }

    private func getAttribute(element: AXUIElement, attribute: String) -> AnyObject? {
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return result == .success ? value : nil
    }

    func invalidateCache() {
        cache.removeAll()
    }
}

enum AccessibilityError: Error {
    case permissionDenied
    case noFocusedApp
    case extractionTimeout
}
