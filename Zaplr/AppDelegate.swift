import Sparkle
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private lazy var menuBar = MenuBarManager(
        onPreferences: { [weak self] in self?.openPreferences() },
        onCheckForUpdates: { [weak self] in
            // Sparkle's window would open under the floating panel, and behind the target if hiding reactivated it.
            self?.overlay.hide(reactivatingTarget: false)
            NSApp.activate(ignoringOtherApps: true)
            self?.updater.checkForUpdates(nil)
        }
    )
    private lazy var hotkeys = HotkeyManager { [weak self] hotkey, frontmostApp in self?.handle(hotkey, frontmostApp: frontmostApp) }
    private let overlay = OverlayController()
    private let updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    /// Kept alive and reused across openings.
    private var preferencesWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AX.configureMessagingTimeout()
        // The prompt adds Zaplr to System Settings › Accessibility, so the user only has to switch it on.
        // The unit tests run inside this app: they must not raise it.
        let isTestHost = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if !isTestHost, !AXIsProcessTrusted() {
            AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        }
        UserDefaults.standard.register(defaults: [MenuBarManager.visibilityDefaultsKey: true])
        menuBar.setVisible(UserDefaults.standard.bool(forKey: MenuBarManager.visibilityDefaultsKey))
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
        case .inputFilter where overlay.isVisible:
            overlay.setFilterMode(.input)
        case .inputFilter:
            overlay.show(targetApp: frontmostApp, filterMode: .input)
        }
    }

    func openPreferences() {
        overlay.hide(reactivatingTarget: false)
        // Accessory apps need the forceful activation to come in front of the app that had focus.
        defer { NSApp.activate(ignoringOtherApps: true) }
        if let preferencesWindow {
            preferencesWindow.makeKeyAndOrderFront(nil)
            return
        }
        let preferences = PreferencesWindow(updater: updater.updater, onMenuBarVisibilityChanged: { [weak self] visible in self?.menuBar.setVisible(visible) })
            .environment(hotkeys)
        let window = NSWindow(contentViewController: NSHostingController(rootView: preferences))
        window.title = "Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        preferencesWindow = window
    }
}
