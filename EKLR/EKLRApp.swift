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

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon (menu bar only app)
        NSApp.setActivationPolicy(.accessory)

        // Setup menu bar
        menuBarManager.setup()
        menuBarManager.onQuitClicked = {
            NSApp.terminate(nil)
        }

        // Register hotkey (Cmd+Shift+Space, keyCode 49 is Space)
        if hotkeyManager.registerHotkey() {
            print("Hotkey registered successfully")
        } else {
            print("Failed to register hotkey")
        }

        hotkeyManager.onHotkeyPressed = { [weak self] in
            self?.showOverlay()
        }
    }

    private func showOverlay() {
        print("Hotkey pressed - showing overlay")
        // Will implement in next task
    }
}
