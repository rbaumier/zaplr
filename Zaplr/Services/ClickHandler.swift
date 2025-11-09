import AppKit
import ApplicationServices

/// Handles element clicking with different click types
class ClickHandler {

    // Store all elements for overlap detection
    private var allElements: [UIElement] = []

    /// Update the list of all elements for overlap detection
    func setAllElements(_ elements: [UIElement]) {
        allElements = elements
        debugLog("🎯 ClickHandler: Updated elements list, count = \(elements.count)")
    }

    /// Set keyboard focus on element using accessibility API
    func setFocusOnElement(_ element: UIElement, targetApp: NSRunningApplication?) {
        debugLog("⌨️ setFocusOnElement() called")
        debugLog("   Element: '\(element.title)' role: \(element.role)")

        // Activate target app FIRST so it can receive focus
        if let targetApp = targetApp {
            targetApp.activate(options: .activateIgnoringOtherApps)
            debugLog("   ✅ Activated target app: \(targetApp.bundleIdentifier ?? "unknown")")
        }

        guard let axElement = element.axElement else {
            debugLog("   ❌ Element has no axElement, cannot set focus")
            return
        }

        // Strategy 1: Try setting AXFocused attribute to true
        debugLog("   Trying to set kAXFocusedAttribute = true")
        let result = AXUIElementSetAttributeValue(axElement, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        if result == .success {
            debugLog("   ✅ Successfully set focus via kAXFocusedAttribute")
            return
        } else {
            debugLog("   ⚠️ kAXFocusedAttribute failed (\(result.rawValue)), trying alternative method")
        }

        // Strategy 2: Try AXFocus action (some apps use this instead)
        debugLog("   Trying AXFocus action")
        let focusResult = AXUIElementPerformAction(axElement, "AXFocus" as CFString)
        if focusResult == .success {
            debugLog("   ✅ Successfully set focus via AXFocus action")
            return
        } else {
            debugLog("   ⚠️ AXFocus action failed (\(focusResult.rawValue))")
        }

        debugLog("   ⚠️ Could not set focus on element (may not be focusable)")
    }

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

        // Try AXPress for elements that have axElement (Swift-extracted elements)
        // This works better for browser tabs and other AXRadioButton elements
        if clickType == .normal, let axElement = element.axElement {
            debugLog("   Trying AXPress action (element has axElement)")
            let result = AXUIElementPerformAction(axElement, kAXPressAction as CFString)
            if result == .success {
                debugLog("   ✅ AXPress succeeded")
                return
            } else {
                debugLog("   ⚠️ AXPress failed (\(result.rawValue)), falling back to mouse simulation")
            }
        }

        // Find a safe click point that avoids overlapping elements
        let clickPoint = findSafeClickPoint(for: element)
        debugLog("   Clicking at: \(clickPoint)")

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

    /// Find a safe click point that avoids overlapping elements
    private func findSafeClickPoint(for targetElement: UIElement) -> CGPoint {
        let targetFrame = targetElement.frame

        // Find overlapping elements (excluding self)
        let overlaps = allElements.filter { other in
            // Skip self using CFHash pointer equality for AXUIElements
            if let targetAX = targetElement.axElement, let otherAX = other.axElement {
                // Use CFHash for robust pointer equality
                if CFHash(targetAX) == CFHash(otherAX) {
                    return false
                }
            } else {
                // Fallback for Rust-extracted elements without AXUIElement
                if other.frame == targetElement.frame && other.title == targetElement.title {
                    return false
                }
            }
            // Check if frames intersect
            return targetFrame.intersects(other.frame)
        }

        if overlaps.isEmpty {
            // No overlaps - use center
            debugLog("   No overlaps detected, using center")
            return CGPoint(
                x: targetFrame.midX,
                y: targetFrame.midY
            )
        }

        debugLog("   ⚠️ Found \(overlaps.count) overlapping elements")
        for overlap in overlaps.prefix(3) {
            debugLog("      - '\(overlap.title.prefix(30))' at \(overlap.frame)")
        }

        // Try to find a point in the target that's NOT in any overlap
        // Strategy: try multiple points - corners and edges
        let padding: CGFloat = 5.0  // Stay 5px from edges
        let testPoints = [
            // Left edge (vertical center)
            CGPoint(x: targetFrame.minX + padding, y: targetFrame.midY),
            // Top-left corner
            CGPoint(x: targetFrame.minX + padding, y: targetFrame.minY + padding),
            // Bottom-left corner
            CGPoint(x: targetFrame.minX + padding, y: targetFrame.maxY - padding),
            // Top edge (horizontal center)
            CGPoint(x: targetFrame.midX, y: targetFrame.minY + padding),
            // Right edge (vertical center)
            CGPoint(x: targetFrame.maxX - padding, y: targetFrame.midY),
            // Bottom edge (horizontal center)
            CGPoint(x: targetFrame.midX, y: targetFrame.maxY - padding),
        ]

        for point in testPoints {
            // Check if point is in target frame
            guard targetFrame.contains(point) else { continue }

            // Check if point is NOT in any overlap frame
            let inOverlap = overlaps.contains { $0.frame.contains(point) }
            if !inOverlap {
                debugLog("   ✅ Found safe point at \(point) (avoiding \(overlaps.count) overlaps)")
                return point
            }
        }

        // Fallback: use center anyway (shouldn't happen often)
        debugLog("   ⚠️ Could not find safe point, using center as fallback")
        return CGPoint(x: targetFrame.midX, y: targetFrame.midY)
    }
}
