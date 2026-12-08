import Sparkle
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let menuBar = MenuBarManager()
    private let hotkeys = HotkeyManager()
    private let overlay = OverlayController()
    private let updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    /// Kept alive and reused across openings.
    private var preferencesWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        menuBar.onPreferences = { [weak self] in self?.openPreferences() }
        menuBar.onCheckForUpdates = { [weak self] in self?.updater.checkForUpdates(nil) }
        menuBar.setVisible(UserDefaults.standard.object(forKey: "showMenuBarIcon") as? Bool ?? true)

        hotkeys.onHotkey = { [weak self] hotkey, frontmostApp in self?.handle(hotkey, frontmostApp: frontmostApp) }
        hotkeys.registerAll()
    }

    /// Launching Zaplr again (Finder, Spotlight) is the way back to Settings when the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openPreferences()
        return false
    }

    private func handle(_ hotkey: Hotkey, frontmostApp: NSRunningApplication?) {
        switch hotkey {
        case .trigger where overlay.isVisible && overlay.filterMode == .input:
            overlay.setFilterMode(.all)
        case .trigger:
            overlay.show(targetApp: frontmostApp)
        case .refresh:
            overlay.rescan()
        case .inputFilter where overlay.isVisible:
            overlay.setFilterMode(.input)
        case .inputFilter:
            overlay.show(targetApp: frontmostApp, filterMode: .input)
        }
    }

    func openPreferences() {
        overlay.hide()
        // Accessory apps need the forceful activation to come in front of the app that had focus.
        defer { NSApp.activate(ignoringOtherApps: true) }
        if let preferencesWindow {
            preferencesWindow.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(contentViewController: NSHostingController(rootView: PreferencesWindow(
            setHotkeysEnabled: { [weak self] enabled in
                if enabled { self?.hotkeys.registerAll() } else { self?.hotkeys.unregisterAll() }
            },
            onMenuBarVisibilityChanged: { [weak self] visible in self?.menuBar.setVisible(visible) }
        )))
        window.title = "Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        preferencesWindow = window
    }
}
