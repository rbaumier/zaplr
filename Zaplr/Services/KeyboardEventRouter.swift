import AppKit

/// Routes keyboard events to appropriate handlers
@MainActor
class KeyboardEventRouter {
    weak var overlayController: SearchInputWindowController?

    /// Handle key event, return nil if consumed
    func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
        // DEBUGGING: Log ALL key events
        debugLog("🔍 KeyboardEventRouter.handleKeyEvent: keyCode=\(event.keyCode), modifiers=\(event.modifierFlags.rawValue)")

        guard let overlay = overlayController else {
            debugLog("❌ handleKeyEvent: overlayController is nil")
            return event
        }

        // Log ALL key events with cmd modifier for debugging
        if event.modifierFlags.contains(.command) {
            debugLog("⌨️ handleKeyEvent: keyCode=\(event.keyCode), cmd=true")
        }

        // Escape key - always close overlay if visible, and focus selected element
        if event.keyCode == 53 {
            if overlay.isVisible {
                if TestingEnvironment.shared.isTestMode {
                    ActionLogger.shared.log("key_pressed", context: ["key": "escape"])
                }
                overlay.hideAndFocusSelected()
                return nil
            }
            return event
        }

        // Use centralized decision logic for all other shortcuts
        guard KeyboardEventManager.shared.shouldInterceptShortcuts(context: "ZaplrApp") else {
            return event
        }

        // Cmd+Alt+Ctrl+Shift+R - rescan
        if event.keyCode == 15 && // R key
           event.modifierFlags.contains(.command) &&
           event.modifierFlags.contains(.option) &&
           event.modifierFlags.contains(.control) &&
           event.modifierFlags.contains(.shift) {
            debugLog("🔄 Rescan hotkey pressed")
            overlay.rescan()
            return nil
        }

        // Option+I - toggle input filter mode
        if event.keyCode == 34 && // I key
           event.modifierFlags.contains(.option) &&
           !event.modifierFlags.contains(.command) &&
           !event.modifierFlags.contains(.control) &&
           !event.modifierFlags.contains(.shift) {
            debugLog("🔍 Option+I: Toggle input filter mode")
            overlay.toggleInputFilterMode()
            return nil
        }

        // Only handle other keys if overlay has results
        guard overlay.results.count > 0 else { return event }

        // Arrow keys - spatial navigation
        if let direction = arrowKeyDirection(from: event.keyCode) {
            debugLog("🏹 Arrow key detected: direction=\(direction), keyCode=\(event.keyCode)")
            handleArrowKey(direction: direction, event: event)
            debugLog("🏹 Arrow key handled, returning nil to consume event")
            return nil
        }

        // Cmd+number shortcuts
        if event.modifierFlags.contains(.command) {
            return handleCmdShortcut(event: event)
        }

        return event
    }

    private func arrowKeyDirection(from keyCode: UInt16) -> NavigationDirection? {
        switch keyCode {
        case 125: return .down
        case 126: return .up
        case 123: return .left
        case 124: return .right
        default: return nil
        }
    }

    private func handleArrowKey(direction: NavigationDirection, event: NSEvent) {
        guard let overlay = overlayController else { return }

        if TestingEnvironment.shared.isTestMode {
            let keyName = "arrow_\(direction)".lowercased()
            ActionLogger.shared.log("key_pressed", context: ["key": keyName])
        }

        let fromIndex = overlay.selectedIndex
        overlay.moveSelectionSpatial(direction: direction)
        let toIndex = overlay.selectedIndex

        if fromIndex != toIndex {
            EventLogger.shared.log(.spatialNavigation(
                direction: "\(direction)",
                fromIndex: fromIndex,
                toIndex: toIndex
            ))

            if TestingEnvironment.shared.isTestMode && toIndex < overlay.results.count {
                let selectedElement = overlay.results[toIndex].element
                ActionLogger.shared.log("element_selected", context: [
                    "index": String(toIndex),
                    "text": selectedElement.title ?? "no-title"
                ])
            }
        }
    }

    private func handleCmdShortcut(event: NSEvent) -> NSEvent? {
        guard let overlay = overlayController else {
            debugLog("❌ handleCmdShortcut: overlayController is nil")
            return event
        }

        debugLog("🔑 ZaplrApp: Cmd shortcut keyCode=\(event.keyCode)")
        debugLog("   Overlay visible: \(overlay.isVisible)")
        debugLog("   Results count: \(overlay.results.count)")

        let numberKeyMap: [UInt16: Int] = [
            18: 0, 19: 1, 20: 2, 21: 3, 23: 4,
            22: 5, 26: 6, 28: 7, 25: 8
        ]

        if let numberIndex = numberKeyMap[event.keyCode] {
            let number = numberIndex + 1  // Convert 0-based to 1-based (cmd+1, cmd+2, etc.)

            debugLog("🔑 CMD+\(number) detected in KeyboardEventRouter")
            debugLog("   numberIndex: \(numberIndex), number: \(number)")
            debugLog("   Calling overlay.selectElementByNumber(\(number))")

            // Use selectElementByNumber which has the correct logic
            overlay.selectElementByNumber(number)

            debugLog("   ✅ overlay.selectElementByNumber(\(number)) completed")
            return nil
        }

        debugLog("   ⚠️ keyCode \(event.keyCode) not in numberKeyMap")
        return event
    }
}
