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
        menuBar.onEnterLicense = { [weak self] in self?.openLicenseWindow() }
        menuBar.onCheckForUpdates = { [weak self] in self?.updater.checkForUpdates(nil) }
        menuBar.onRemoveLicense = { [weak self] in
            License.removeKey()
            self?.refreshLicenseStatus()
        }
        menuBar.setVisible(UserDefaults.standard.object(forKey: "showMenuBarIcon") as? Bool ?? true)

        hotkeys.onHotkey = { [weak self] hotkey, frontmostApp in self?.handle(hotkey, frontmostApp: frontmostApp) }
        hotkeys.onPreferencesShortcut = { [weak self] in self?.openPreferences() }
        hotkeys.shouldInterceptPreferences = { [weak self] in NSApp.isActive || self?.overlay.isVisible == true }
        overlay.isPreferencesOpen = { [weak self] in self?.windows["preferences"]?.isVisible == true }
        hotkeys.registerAll()

        refreshLicenseStatus()
    }

    private func handle(_ hotkey: Hotkey, frontmostApp: NSRunningApplication?) {
        if hotkey != .refresh, licenseStatus.isBlocked {
            openTrialExpiredWindow()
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
        overlay.hide()
        showWindow("preferences", title: "Settings", PreferencesWindow(
            onShortcutChanged: { [weak self] in self?.hotkeys.registerAll() },
            onMenuBarVisibilityChanged: { [weak self] visible in self?.menuBar.setVisible(visible) }
        ))
    }

    private func openLicenseWindow() {
        showWindow("license", title: "Enter License", LicenseWindow { [weak self] in
            self?.windows["trial"]?.close()
            self?.refreshLicenseStatus()
        })
    }

    private func openTrialExpiredWindow() {
        showWindow("trial", title: "Trial Expired", TrialExpiredPopup { [weak self] in self?.openLicenseWindow() })
    }

    private func showWindow(_ id: String, title: String, _ content: some View) {
        defer { NSApp.activate() }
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
