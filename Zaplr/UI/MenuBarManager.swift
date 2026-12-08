import AppKit

/// The status bar item and its menu.
final class MenuBarManager: NSObject {
    var onPreferences: (() -> Void)?
    var onEnterLicense: (() -> Void)?
    var onRemoveLicense: (() -> Void)?
    var onCheckForUpdates: (() -> Void)?

    private var statusItem: NSStatusItem?
    private var licenseStatus = LicenseStatus.trialActive(daysRemaining: License.trialDays)

    func setVisible(_ visible: Bool) {
        if visible, statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            let image = NSImage(named: "menubar-icon")
            image?.size = NSSize(width: 16, height: 16)
            image?.isTemplate = true
            item.button?.image = image
            statusItem = item
            rebuildMenu()
        } else if !visible, let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    func update(licenseStatus: LicenseStatus) {
        self.licenseStatus = licenseStatus
        rebuildMenu()
    }

    private func rebuildMenu() {
        let license = NSMenu()
        let status = NSMenuItem(title: licenseStatus.displayMessage, action: nil, keyEquivalent: "")
        status.isEnabled = false
        license.addItem(status)
        license.addItem(.separator())
        license.addItem(item("Enter License...", #selector(enterLicense)))
        license.addItem(item("Buy License", #selector(buyLicense)))
        if License.storedKey != nil {
            license.addItem(.separator())
            license.addItem(item("Remove License", #selector(removeLicense)))
        }

        let menu = NSMenu()
        let licenseItem = NSMenuItem(title: "License", action: nil, keyEquivalent: "")
        licenseItem.submenu = license
        menu.addItem(licenseItem)
        menu.addItem(.separator())
        menu.addItem(item("Check for Updates...", #selector(checkForUpdates)))
        menu.addItem(item("Settings...", #selector(preferences), key: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Zaplr", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem?.menu = menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func preferences() { onPreferences?() }
    @objc private func enterLicense() { onEnterLicense?() }
    @objc private func removeLicense() { onRemoveLicense?() }
    @objc private func checkForUpdates() { onCheckForUpdates?() }
    @objc private func buyLicense() { NSWorkspace.shared.open(License.checkoutURL) }
}
