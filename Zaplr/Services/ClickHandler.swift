import AppKit
import ApplicationServices

/// Handles element clicking with different click types
class ClickHandler {

    /// Click element with specified type
    func clickElement(_ element: UIElement, clickType: ClickType, targetApp: NSRunningApplication?) {
        debugLog("🖱️ clickElement() called")
        debugLog("   Element: '\(element.title)' role: \(element.role)")
        debugLog("   clickType: \(clickType)")

        // Activate target app FIRST so it receives the click
        if let targetApp = targetApp {
            targetApp.activate(options: .activateIgnoringOtherApps)
            debugLog("   ✅ Activated target app: \(targetApp.bundleIdentifier ?? "unknown")")
        }

        // Use stored frame for click position
        let clickPoint = CGPoint(
            x: element.frame.origin.x + element.frame.width / 2,
            y: element.frame.origin.y + element.frame.height / 2
        )
        debugLog("   Clicking at center: \(clickPoint)")

        // Always use mouse simulation for consistent behavior
        debugLog("   Using mouse simulation for consistent click behavior")

        switch clickType {
        case .normal:
            performNormalClick(at: clickPoint, isFinder: targetApp?.bundleIdentifier == Constants.finderBundleID)

        case .cmdClick:
            performCmdClick(at: clickPoint)

        case .rightClick:
            performRightClick(at: clickPoint)
        }
    }

    private func performNormalClick(at point: CGPoint, isFinder: Bool) {
        let needsDoubleClick = isFinder

        if needsDoubleClick {
            debugLog("   Simulating double-click for Finder")

            let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .init()

            // First click
            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            // Second click
            event?.setIntegerValueField(.mouseEventClickState, value: 2)
            event?.type = .leftMouseDown
            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            debugLog("   Double-click sent")
        } else {
            debugLog("   Simulating single-click")

            let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .init()

            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            debugLog("   Single-click sent")
        }
    }

    private func performCmdClick(at point: CGPoint) {
        debugLog("   Simulating Cmd+click")

        let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
        event?.setIntegerValueField(.mouseEventClickState, value: 1)
        event?.flags = .maskCommand

        event?.post(tap: .cghidEventTap)
        event?.type = .leftMouseUp
        event?.post(tap: .cghidEventTap)

        debugLog("   Cmd+click sent")
    }

    private func performRightClick(at point: CGPoint) {
        debugLog("   Simulating right-click")

        let event = CGEvent(mouseEventSource: nil, mouseType: .rightMouseDown, mouseCursorPosition: point, mouseButton: .right)
        event?.setIntegerValueField(.mouseEventClickState, value: 1)
        event?.flags = .init()

        event?.post(tap: .cghidEventTap)
        event?.type = .rightMouseUp
        event?.post(tap: .cghidEventTap)

        debugLog("   Right-click sent")
    }
}
