import Foundation
import ApplicationServices

/// Handles recursive traversal of accessibility element tree
/// Encapsulates all tree traversal logic, filtering, and special cases
class ElementTreeTraversal {
    private let propertyExtractor: ElementPropertyExtractor
    private let specialCaseHandlers: SpecialCaseHandlers

    init(propertyExtractor: ElementPropertyExtractor, specialCaseHandlers: SpecialCaseHandlers) {
        self.propertyExtractor = propertyExtractor
        self.specialCaseHandlers = specialCaseHandlers
    }

    /// Main recursive extraction method
    func extractElementsRecursive(from element: AXUIElement, windowFrame: CGRect?, timeout: TimeInterval, bundleIdentifier: String? = nil, depth: Int = 0, isInMainContent: Bool = false) async -> [UIElement] {
        let startTime = Date()
        var elements: [UIElement] = []

        // OPTIMIZATION: Limit recursion depth to avoid traversing entire tree
        let maxDepth = 20
        if depth > maxDepth {
            return []
        }

        // MEGA-BATCH OPTIMIZATION: Fetch ALL attributes in ONE IPC call
        let attrs = propertyExtractor.getAttributes(element: element, attributes: [
            kAXRoleAttribute,
            kAXChildrenAttribute,
            kAXTitleAttribute,
            kAXValueAttribute,
            kAXPositionAttribute,
            kAXSizeAttribute,
            kAXHiddenAttribute
        ])

        // Extract role from batched attributes
        guard let role = attrs[kAXRoleAttribute] as? String else {
            debugLog("   ⚠️ Element has no role attribute - skipping")
            return []
        }

        // SEMANTIC PRUNING: Skip elements that never contain clickable content
        let ignoredRoles = [
            "AXMenuBar", "AXMenu", "AXMenuItem", "AXMenuBarItem",
            "AXScrollBar", "AXSplitter", "AXToolbar"
        ]

        if ignoredRoles.contains(role) {
            debugLog("   ✂️ IGNORED: \(role) (semantic pruning)")
            return []
        }

        // GEOMETRIC PRUNING: Skip elements entirely outside the window frame
        if let windowFrame = windowFrame, role != "AXApplication" {
            if let position = attrs[kAXPositionAttribute],
               let size = attrs[kAXSizeAttribute] {
                var point = CGPoint.zero
                var rectSize = CGSize.zero

                guard let positionValue = position as? AXValue,
                      AXValueGetValue(positionValue, .cgPoint, &point) else {
                    debugLog("⚠️ Failed to get position value for geometric pruning")
                    return []
                }

                guard let sizeValue = size as? AXValue,
                      AXValueGetValue(sizeValue, .cgSize, &rectSize) else {
                    debugLog("⚠️ Failed to get size value for geometric pruning")
                    return []
                }

                let elementFrame = CGRect(origin: point, size: rectSize)

                if !windowFrame.intersects(elementFrame) && elementFrame != .zero {
                    debugLog("   ✂️ PRUNED: \(role) off-screen at \(elementFrame) (window: \(windowFrame))")
                    return []
                }
            }
        }

        debugLog("🔎 Checking element: role=\(role), depth=\(depth), isInMainContent=\(isInMainContent)")

        // MAIN CONTENT DETECTION: When we encounter AXWebArea, mark all descendants as main content
        var currentIsInMainContent = isInMainContent
        if role == AXRole.webArea.rawValue {
            currentIsInMainContent = true
            Logger.shared.log("🌐 Found AXWebArea, extracting web elements (main content)...")
            debugLog("📍 Using WebArea extraction path - marking all descendants as main content")
        }

        // Special handling for WebArea - use search predicates for web content
        if role == "AXWebArea" {
            if let webElements = specialCaseHandlers.extractWebAreaElements(from: element) {
                Logger.shared.log("✨ Extracted \(webElements.count) web elements")
                elements.append(contentsOf: webElements)
            } else {
                Logger.shared.log("⚠️ WebArea extraction returned nil")
            }
            return elements
        }

        // Check if element is clickable
        let clickableRoles = ["AXButton", "AXLink", "AXMenuItem", "AXPopUpButton",
                              "AXCheckBox", "AXRadioButton", "AXTextField", "AXTextArea",
                              "AXRow", "AXStaticText"]

        // Try to extract element if it's a clickable role
        if clickableRoles.contains(role) {
            if let uiElement = tryExtractElement(from: element, role: role, attrs: attrs, bundleIdentifier: bundleIdentifier, isInMainContent: currentIsInMainContent) {
                elements.append(uiElement)
            }
        }

        // Check timeout
        if Date().timeIntervalSince(startTime) > timeout {
            return elements
        }

        // Recursively get children
        if let children = attrs[kAXChildrenAttribute] as? [AXUIElement] {
            if children.count > 0 {
                debugLog("   → Element \(role) has \(children.count) children, recursing...")
                for (i, child) in children.enumerated() {
                    if let childRole = propertyExtractor.getAttribute(element: child, attribute: kAXRoleAttribute) as? String {
                        debugLog("      📋 Child \(i+1)/\(children.count): \(childRole)")
                    } else {
                        debugLog("      ⚠️ Child \(i+1)/\(children.count): NO ROLE!")
                    }
                }
            }

            // FINDER SPECIAL CASE: Handle AXRow elements specially
            if await handleFinderRow(children, elements: &elements, role: role, bundleIdentifier: bundleIdentifier, windowFrame: windowFrame, timeout: timeout, startTime: startTime, depth: depth, isInMainContent: currentIsInMainContent) {
                return elements
            }

            for (index, child) in children.enumerated() {
                if Date().timeIntervalSince(startTime) > timeout {
                    debugLog("   ⏱️ Timeout reached at depth \(depth)")
                    break
                }
                elements.append(contentsOf: await extractElementsRecursive(from: child, windowFrame: windowFrame, timeout: timeout - Date().timeIntervalSince(startTime), bundleIdentifier: bundleIdentifier, depth: depth + 1, isInMainContent: currentIsInMainContent))
            }
        } else {
            if role != "AXStaticText" {
                debugLog("   → Element \(role) has no children")
            }
        }

        return elements
    }

    /// Handle Finder AXRow special case: only extract first AXCell (file name)
    private func handleFinderRow(_ children: [AXUIElement], elements: inout [UIElement], role: String, bundleIdentifier: String?, windowFrame: CGRect?, timeout: TimeInterval, startTime: Date, depth: Int, isInMainContent: Bool) async -> Bool {
        guard bundleIdentifier == Constants.finderBundleID && role == AXRole.row.rawValue else {
            return false
        }

        debugLog("   🗂️ FINDER ROW: Only extracting first cell (file name)")

        if let firstCell = children.first(where: { child in
            if let childRole = propertyExtractor.getAttribute(element: child, attribute: kAXRoleAttribute) as? String {
                return childRole == AXRole.cell.rawValue
            }
            return false
        }) {
            elements.append(contentsOf: await extractElementsRecursive(from: firstCell, windowFrame: windowFrame, timeout: timeout - Date().timeIntervalSince(startTime), bundleIdentifier: bundleIdentifier, depth: depth + 1, isInMainContent: isInMainContent))
        }

        return true
    }

    /// Try to extract a UI element from an AXUIElement if it meets inclusion criteria
    private func tryExtractElement(from element: AXUIElement, role: String, attrs: [String: AnyObject], bundleIdentifier: String?, isInMainContent: Bool) -> UIElement? {
        let subrole = propertyExtractor.getAttribute(element: element, attribute: kAXSubroleAttribute) as? String
        let windowControlSubroles = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]

        // FILTER 1: Skip window control buttons
        if let subrole = subrole, windowControlSubroles.contains(subrole) {
            debugLog("   ✂️ FILTERED: Window control button (\(subrole)) - skipping extraction")
            return nil
        }

        // FILTER 2: Skip hidden elements
        if let hidden = attrs[kAXHiddenAttribute] as? Bool, hidden {
            debugLog("   ✂️ FILTERED: Hidden element - skipping extraction")
            return nil
        }

        // Extract title from various sources
        var title: String? = nil

        // PRIORITY 1: Try Title, Value, Description, Help attributes
        title = attrs[kAXTitleAttribute] as? String
        if title == nil || title?.isEmpty == true {
            title = attrs[kAXValueAttribute] as? String
        }
        if title == nil || title?.isEmpty == true {
            title = propertyExtractor.getAttribute(element: element, attribute: kAXDescriptionAttribute) as? String
        }
        if title == nil || title?.isEmpty == true {
            title = propertyExtractor.getAttribute(element: element, attribute: kAXHelpAttribute) as? String
        }

        // PRIORITY 2: Try to get title from children
        if (title == nil || title?.isEmpty == true), let children = attrs[kAXChildrenAttribute] as? [AXUIElement], !children.isEmpty {
            for child in children {
                if let childTitle = propertyExtractor.getAttribute(element: child, attribute: kAXTitleAttribute) as? String, !childTitle.isEmpty {
                    title = childTitle
                    debugLog("   📝 Got title from child: '\(childTitle)'")
                    break
                } else if let childValue = propertyExtractor.getAttribute(element: child, attribute: kAXValueAttribute) as? String, !childValue.isEmpty {
                    title = childValue
                    debugLog("   📝 Got value from child: '\(childValue)'")
                    break
                }
            }
        }

        // PRIORITY 3: Check subrole, then role as fallback
        if title == nil || title?.isEmpty == true {
            if let subrole = subrole {
                title = subrole.replacingOccurrences(of: "AX", with: "")
                debugLog("   📝 No title found, using subrole: '\(title!)'")
            } else {
                title = role.replacingOccurrences(of: "AX", with: "")
                debugLog("   📝 No title found, using role as fallback: '\(title!)'")
            }
        }

        // Extract position and size
        var point = CGPoint.zero
        var rectSize = CGSize.zero

        if let position = attrs[kAXPositionAttribute] {
            guard let positionValue = position as? AXValue,
                  AXValueGetValue(positionValue, .cgPoint, &point) else {
                debugLog("⚠️ Failed to get position value")
                return nil
            }
        }

        if let size = attrs[kAXSizeAttribute] {
            guard let sizeValue = size as? AXValue,
                  AXValueGetValue(sizeValue, .cgSize, &rectSize) else {
                debugLog("⚠️ Failed to get size value")
                return nil
            }
        }

        let frame = CGRect(origin: point, size: rectSize)

        // FILTER 3: Size check - minimum 5x5 pixels
        let meetsMinimumSize = frame.width >= 5 && frame.height >= 5

        // FILTER 4: Finder row containers should not be added
        let isFinderRowContainer = bundleIdentifier == Constants.finderBundleID &&
                                   (role == AXRole.row.rawValue || role == AXRole.outlineRow.rawValue)

        debugLog("📦 Element: '\(title ?? "NO TITLE")' (\(role)) - x:\(String(format: "%.1f", frame.origin.x)) y:\(String(format: "%.1f", frame.origin.y)) w:\(String(format: "%.1f", frame.width)) h:\(String(format: "%.1f", frame.height)) - \(meetsMinimumSize && !isFinderRowContainer ? "✅ INCLUDED" : "❌ FILTERED (\(isFinderRowContainer ? "Finder AXRow container" : "too small"))")")

        guard meetsMinimumSize && !isFinderRowContainer else {
            return nil
        }

        return UIElement(title: title!, role: role, frame: frame, axElement: element, isFromMainContent: isInMainContent)
    }
}
