import SwiftUI

@main
struct ZaplrApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
            .commands {
                // ⌘, itself is caught system-wide by HotkeyManager's event tap.
                CommandGroup(replacing: .appSettings) {
                    Button("Settings...") { appDelegate.openPreferences() }
                }
            }
    }
}
