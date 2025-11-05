import AppKit

/// Routes keyboard events to appropriate handlers
class KeyboardEventRouter {
    weak var overlayController: SearchInputWindowController?

    /// Handle key event, return nil if consumed
    func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
        guard let overlay = overlayController else { return event }

        // Escape key - always close overlay if visible
        if event.keyCode == 53 {
            if overlay.isVisible {
                if TestingEnvironment.shared.isTestMode {
                    ActionLogger.shared.log("key_pressed", context: ["key": "escape"])
                }
                overlay.hide()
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

        // Only handle other keys if overlay has results
        guard overlay.results.count > 0 else { return event }

        // Arrow keys - spatial navigation
        if let direction = arrowKeyDirection(from: event.keyCode) {
            handleArrowKey(direction: direction, event: event)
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
        guard let overlay = overlayController else { return event }

        debugLog("🔑 ZaplrApp: Cmd shortcut keyCode=\(event.keyCode)")

        let numberKeyMap: [UInt16: Int] = [
            18: 0, 19: 1, 20: 2, 21: 3, 23: 4,
            22: 5, 26: 6, 28: 7, 25: 8
        ]

        if let numberIndex = numberKeyMap[event.keyCode] {
            let targetIndex = overlay.shortcutStartIndex + numberIndex

            debugLog("🔢 Number shortcut: cmd+\(numberIndex + 1) → index \(targetIndex)")

            guard targetIndex < overlay.results.count else {
                debugLog("   ⚠️ Index out of bounds")
                return nil
            }

            let result = overlay.results[targetIndex]
            let keepOpen = event.modifierFlags.contains(.shift)
            overlay.onElementSelected?(result.element, .normal, keepOpen)
            return nil
        }

        return event
    }
}
