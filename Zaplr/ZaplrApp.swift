import SwiftUI

@main
struct ZaplrApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
            .commands {
                CommandGroup(replacing: .appSettings) {
                    Button("Settings...") { appDelegate.openPreferences() }
                        .keyboardShortcut(",")
                }
            }
    }
}
