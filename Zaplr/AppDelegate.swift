import Sparkle
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let menuBar = MenuBarManager()
    private let hotkeys = HotkeyManager()
    private let overlay = OverlayController()
    private let updater = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    private var licenseStatus = LicenseStatus.trialActive(daysRemaining: License.trialDays)
    /// Kept alive (and reused) while open.
    private var windows: [String: NSWindow] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        menuBar.onPreferences = { [weak self] in self?.openPreferences() }
        menuBar.onEnterLicense = { [weak self] in self?.openLicenseSettings() }
        menuBar.onCheckForUpdates = { [weak self] in self?.updater.checkForUpdates(nil) }
        menuBar.setVisible(UserDefaults.standard.object(forKey: "showMenuBarIcon") as? Bool ?? true)

        hotkeys.onHotkey = { [weak self] hotkey, frontmostApp in self?.handle(hotkey, frontmostApp: frontmostApp) }
        hotkeys.registerAll()

        refreshLicenseStatus()
    }

    /// Launching Zaplr again (Finder, Spotlight) is the way back to Settings when the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openPreferences()
        return false
    }

    private func handle(_ hotkey: Hotkey, frontmostApp: NSRunningApplication?) {
        if hotkey != .refresh, licenseStatus.isBlocked {
            // The launch check may have run before the network was up (start at login): check again first.
            Task {
                licenseStatus = await License.status()
                menuBar.update(licenseStatus: licenseStatus)
                if licenseStatus.isBlocked { openTrialExpiredWindow() } else { handle(hotkey, frontmostApp: frontmostApp) }
            }
            return
        }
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

    private func refreshLicenseStatus() {
        Task {
            licenseStatus = await License.status()
            menuBar.update(licenseStatus: licenseStatus)
        }
    }

    // MARK: - Windows

    func openPreferences() {
        showWindow("preferences", title: "Settings", PreferencesWindow(
            setHotkeysEnabled: { [weak self] enabled in
                if enabled { self?.hotkeys.registerAll() } else { self?.hotkeys.unregisterAll() }
            },
            onMenuBarVisibilityChanged: { [weak self] visible in self?.menuBar.setVisible(visible) },
            onLicenseChanged: { [weak self] in self?.refreshLicenseStatus() }
        ))
    }

    private func openLicenseSettings() {
        // PreferencesWindow's tab selection is stored there; an open window switches tab too.
        UserDefaults.standard.set("License", forKey: "selectedPreferenceSection")
        openPreferences()
    }

    private func openTrialExpiredWindow() {
        showWindow("trial", title: "Trial Expired", TrialExpiredPopup { [weak self] in
            self?.windows["trial"]?.close()
            self?.openLicenseSettings()
        })
    }

    private func showWindow(_ id: String, title: String, _ content: some View) {
        overlay.hide()
        // Accessory apps need the forceful activation to come in front of the app that had focus.
        defer { NSApp.activate(ignoringOtherApps: true) }
        if let window = windows[id], window.isVisible {
            window.makeKeyAndOrderFront(nil)
            return
        }
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = title
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        windows[id] = window
    }
}
