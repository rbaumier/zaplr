import SwiftUI

@main
struct EKLRApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    let menuBarManager = MenuBarManager()
    let hotkeyManager = HotkeyManager()
    let overlayController = OverlayWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        menuBarManager.setup()
        menuBarManager.onQuitClicked = {
            NSApp.terminate(nil)
        }

        if hotkeyManager.registerHotkey() {
            print("Hotkey registered successfully")
        }

        hotkeyManager.onHotkeyPressed = { [weak self] in
            self?.showOverlay()
        }

        overlayController.onElementSelected = { [weak self] element, keepOpen in
            self?.clickElement(element, keepOpen: keepOpen)
        }

        // Setup local event monitor for arrow keys and cmd+numbers
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            return self?.handleKeyEvent(event) ?? event
        }
    }

    private func showOverlay() {
        overlayController.show()
    }

    private func clickElement(_ element: UIElement, keepOpen: Bool) {
        let result = AXUIElementPerformAction(element.axElement, kAXPressAction as CFString)

        if result != .success {
            print("Failed to click element: \(result.rawValue)")

            // Show notification
            let notification = NSUserNotification()
            notification.title = "Click Failed"
            notification.informativeText = "Could not click '\(element.title)'. The element may no longer be available."
            notification.soundName = NSUserNotificationDefaultSoundName

            NSUserNotificationCenter.default.deliver(notification)

            // Retry once after delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                let retryResult = AXUIElementPerformAction(element.axElement, kAXPressAction as CFString)
                if retryResult == .success {
                    print("Retry successful")
                }
            }
        }
    }

    private func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
        // Only handle if overlay is visible
        guard overlayController.results.count > 0 else { return event }

        // Arrow keys
        if event.keyCode == 125 { // Down
            overlayController.moveSelection(by: 1)
            return nil
        } else if event.keyCode == 126 { // Up
            overlayController.moveSelection(by: -1)
            return nil
        }

        // Cmd+1 through Cmd+0
        if event.modifierFlags.contains(.command) {
            let keyMap: [UInt16: Int] = [
                18: 0, 19: 1, 20: 2, 21: 3, 23: 4,
                22: 5, 26: 6, 28: 7, 25: 8, 29: 9
            ]

            if let index = keyMap[event.keyCode], index < overlayController.results.count {
                let result = overlayController.results[index]
                let keepOpen = event.modifierFlags.contains(.shift)
                overlayController.onElementSelected?(result.element, keepOpen)
                return nil
            }
        }

        // Escape
        if event.keyCode == 53 {
            overlayController.hide()
            return nil
        }

        return event
    }
}
