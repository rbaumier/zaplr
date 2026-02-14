import AppKit
import ApplicationServices

/// Handles element clicking with different click types
class ClickHandler {

    // Store all elements for overlap detection
    private var allElements: [UIElement] = []

    // Shared property extractor to avoid code duplication
    private let propertyExtractor = ElementPropertyExtractor()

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

        // Try to focus the element or its first focusable parent
        if trySetFocusOnElement(axElement, elementTitle: element.title) {
            return
        }

        // Element not focusable, try to find focusable parent
        debugLog("   🔍 Element not focusable, searching for focusable parent...")
        if let focusableParent = findFocusableParent(of: axElement) {
            var parentTitle: String = "unknown"
            if let titleValue = getAttribute(element: focusableParent, attribute: kAXTitleAttribute) as? String {
                parentTitle = titleValue
            } else if let roleValue = getAttribute(element: focusableParent, attribute: kAXRoleAttribute) as? String {
                parentTitle = "[\(roleValue)]"
            }

            debugLog("   ✅ Found focusable parent: \(parentTitle)")
            _ = trySetFocusOnElement(focusableParent, elementTitle: parentTitle)
        } else {
            debugLog("   ⚠️ No focusable parent found")
        }
    }

    /// Try to set focus on a specific AXUIElement
    /// Returns true if successful, false otherwise
    private func trySetFocusOnElement(_ axElement: AXUIElement, elementTitle: String) -> Bool {
        // Strategy 1: Try setting AXFocused attribute to true
        debugLog("   Trying to set kAXFocusedAttribute = true on '\(elementTitle)'")
        let result = AXUIElementSetAttributeValue(axElement, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        if result == .success {
            debugLog("   ✅ Successfully set focus via kAXFocusedAttribute")
            return true
        } else {
            debugLog("   ⚠️ kAXFocusedAttribute failed (\(result.rawValue)), trying alternative method")
        }

        // Strategy 2: Try AXFocus action (some apps use this instead)
        debugLog("   Trying AXFocus action on '\(elementTitle)'")
        let focusResult = AXUIElementPerformAction(axElement, "AXFocus" as CFString)
        if focusResult == .success {
            debugLog("   ✅ Successfully set focus via AXFocus action")
            return true
        } else {
            debugLog("   ⚠️ AXFocus action failed (\(focusResult.rawValue))")
        }

        return false
    }

    /// Find the first focusable parent in the hierarchy
    /// Returns nil if no focusable parent found
    private func findFocusableParent(of element: AXUIElement) -> AXUIElement? {
        var current = element
        var depth = 0
        let maxDepth = 10  // Prevent infinite loops

        while depth < maxDepth {
            // Get parent
            guard let parentValue = getAttribute(element: current, attribute: kAXParentAttribute),
                  let parent = AXSafeCast.toAXElement(parentValue) else {
                debugLog("      No more parents at depth \(depth)")
                return nil
            }

            depth += 1

            // Check if parent is focusable by testing if kAXFocusedAttribute is settable
            var settable: DarwinBoolean = false
            let settableResult = AXUIElementIsAttributeSettable(parent, kAXFocusedAttribute as CFString, &settable)

            if settableResult == .success && settable.boolValue {
                debugLog("      Parent at depth \(depth) is focusable (kAXFocusedAttribute is settable)")
                return parent
            }

            debugLog("      Parent at depth \(depth) not focusable, continuing...")
            current = parent
        }

        debugLog("      Reached max depth (\(maxDepth)) without finding focusable parent")
        return nil
    }

    /// Get attribute value from AXUIElement (delegated to shared property extractor)
    private func getAttribute(element: AXUIElement, attribute: String) -> AnyObject? {
        return propertyExtractor.getAttribute(element: element, attribute: attribute)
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


        // Special handling for input fields: set focus instead of clicking
        // AXPress on text fields doesn't reliably focus them
        if clickType == .normal && element.hasAnyRole([.textField, .textArea, .searchField]) {
            debugLog("   ⌨️ Element is input field, setting focus instead of clicking")
            setFocusOnElement(element, targetApp: targetApp)
            return
        }

        // Try AXPress ONLY for native macOS elements where it works reliably
        // Web elements (buttons, links, images in browsers) report success but don't actually click
        // Use whitelist approach: only these native roles work well with AXPress
        // NOTE: popUpButton, radioButton, checkBox removed - work for native but not web elements
        let rolesWithReliableAXPress: Set<String> = [
            AXRole.menuItem.rawValue,       // Menu items
            AXRole.menuBarItem.rawValue,    // Menu bar items
        ]
        // Skip AXPress for browsers - always use mouse simulation for web content
        let isBrowser = targetApp?.bundleIdentifier.map { Constants.supportedBrowserSet.contains($0) } ?? false
        debugLog("   targetApp: \(targetApp?.bundleIdentifier ?? "nil"), isBrowser: \(isBrowser)")
        if clickType == .normal, let axElement = element.axElement, rolesWithReliableAXPress.contains(element.role), !isBrowser {
            debugLog("   Trying AXPress action (element has axElement, role=\(element.role))")
            let result = AXUIElementPerformAction(axElement, kAXPressAction as CFString)
            debugLog("   AXPress result code: \(result.rawValue)")
            if result == .success {
                debugLog("   ✅ AXPress succeeded - should have clicked element")
                return
            } else {
                debugLog("   ⚠️ AXPress failed (\(result.rawValue)), falling back to mouse simulation")
            }
        } else {
            debugLog("   Skipping AXPress: clickType=\(clickType), hasAxElement=\(element.axElement != nil), role=\(element.role)")
        }

        // For multi-line browser links, click at top-right of bounding box
        // Center of bounding box may land on non-link text (AX reports bounding rect for inline wrapped elements)
        // Use height-scaled padding to stay inside border-radius of styled buttons
        let clickPoint: CGPoint
        let isMultiLineBrowserLink = isBrowser && element.hasRole(.link) && element.frame.height > 25
        if isMultiLineBrowserLink {
            let inset = max(Constants.clickSafePadding, element.frame.height * 0.25)
            clickPoint = CGPoint(
                x: element.frame.maxX - inset,
                y: element.frame.minY + inset
            )
            debugLog("   📐 Multi-line browser link: clicking top-right (inset=\(inset)) at \(clickPoint)")
        } else {
            // Find a safe click point that avoids overlapping elements
            clickPoint = findSafeClickPoint(for: element)
        }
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
            debugLog("   Simulating double-click for Finder at \(point)")

            let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
            debugLog("      Created CGEvent: \(event != nil ? "✅" : "❌")")
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .init()

            // First click
            event?.post(tap: .cgSessionEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cgSessionEventTap)

            // Second click
            event?.setIntegerValueField(.mouseEventClickState, value: 2)
            event?.type = .leftMouseDown
            event?.post(tap: .cgSessionEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cgSessionEventTap)

            debugLog("   Double-click sent ✅")
        } else {
            debugLog("   Simulating single-click at \(point)")

            let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
            debugLog("      Created CGEvent: \(event != nil ? "✅" : "❌")")
            guard event != nil else {
                debugLog("      ❌ FAILED to create CGEvent - check accessibility permissions!")
                return
            }
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .init()

            event?.post(tap: .cgSessionEventTap)
            debugLog("      Posted mouseDown to cgSessionEventTap ✅")
            event?.type = .leftMouseUp
            event?.post(tap: .cgSessionEventTap)
            debugLog("      Posted mouseUp to cgSessionEventTap ✅")

            debugLog("   Single-click sent ✅")
        }
    }

    private func performCmdClick(at point: CGPoint) {
        debugLog("   Simulating Cmd+click")

        let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
        event?.setIntegerValueField(.mouseEventClickState, value: 1)
        event?.flags = .maskCommand

        event?.post(tap: .cgSessionEventTap)
        event?.type = .leftMouseUp
        event?.post(tap: .cgSessionEventTap)

        debugLog("   Cmd+click sent")
    }

    private func performRightClick(at point: CGPoint) {
        debugLog("   Simulating right-click")

        let event = CGEvent(mouseEventSource: nil, mouseType: .rightMouseDown, mouseCursorPosition: point, mouseButton: .right)
        event?.setIntegerValueField(.mouseEventClickState, value: 1)
        event?.flags = .init()

        event?.post(tap: .cgSessionEventTap)
        event?.type = .rightMouseUp
        event?.post(tap: .cgSessionEventTap)

        debugLog("   Right-click sent")
    }

    /// Find a safe click point that avoids overlapping elements
    func findSafeClickPoint(for targetElement: UIElement) -> CGPoint {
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
        let padding: CGFloat = Constants.clickSafePadding  // Stay from edges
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
