import SwiftUI

@main
struct ZaplrApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    appDelegate.openPreferences()
                }
                // CMD+comma handled by CGEventTap in HotkeyManager for system-wide interception
            }
        }
    }
}

enum ClickType {
    case normal         // Normal click
    case cmdClick       // Cmd+click (open in new tab/window)
    case rightClick     // Right-click (context menu)
}
