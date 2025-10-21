import AppKit
import SwiftUI

class MenuBarManager {
    private var statusItem: NSStatusItem?
    private var licenseStatus: LicenseStatus = .trialActive(daysRemaining: 15)

    var onPreferencesClicked: (() -> Void)?
    var onQuitClicked: (() -> Void)?
    var onEnterLicenseClicked: (() -> Void)?
    var onBuyLicenseClicked: (() -> Void)?
    var onRemoveLicenseClicked: (() -> Void)?

    func setup() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "Zaplr")
            button.image?.isTemplate = true
        }

        updateMenu()
    }

    func updateLicenseStatus(_ status: LicenseStatus) {
        licenseStatus = status
        updateMenu()
    }

    private func updateMenu() {
        let menu = NSMenu()

        // License menu
        let licenseMenuItem = NSMenuItem(title: "License", action: nil, keyEquivalent: "")
        let licenseSubmenu = NSMenu()

        // License status (disabled text item)
        let statusMenuItem = NSMenuItem(title: licenseStatus.displayMessage, action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        licenseSubmenu.addItem(statusMenuItem)

        licenseSubmenu.addItem(NSMenuItem.separator())

        // Enter License...
        licenseSubmenu.addItem(NSMenuItem(title: "Enter License...", action: #selector(enterLicenseClicked), keyEquivalent: ""))

        // Buy License
        licenseSubmenu.addItem(NSMenuItem(title: "Buy License", action: #selector(buyLicenseClicked), keyEquivalent: ""))

        // Remove License (only if license key exists)
        if LicenseManager.shared.getLicenseKey() != nil {
            licenseSubmenu.addItem(NSMenuItem.separator())
            licenseSubmenu.addItem(NSMenuItem(title: "Remove License", action: #selector(removeLicenseClicked), keyEquivalent: ""))
        }

        licenseMenuItem.submenu = licenseSubmenu
        menu.addItem(licenseMenuItem)

        menu.addItem(NSMenuItem.separator())

        // Preferences
        menu.addItem(NSMenuItem(title: "Preferences...", action: #selector(preferencesClicked), keyEquivalent: ","))

        menu.addItem(NSMenuItem.separator())

        // Quit
        menu.addItem(NSMenuItem(title: "Quit Zaplr", action: #selector(quitClicked), keyEquivalent: "q"))

        statusItem?.menu = menu

        // Set target for menu items
        for item in menu.items {
            item.target = self
            if let submenu = item.submenu {
                for subitem in submenu.items {
                    subitem.target = self
                }
            }
        }
    }

    @objc private func preferencesClicked() {
        onPreferencesClicked?()
    }

    @objc private func quitClicked() {
        onQuitClicked?()
    }

    @objc private func enterLicenseClicked() {
        onEnterLicenseClicked?()
    }

    @objc private func buyLicenseClicked() {
        if let url = URL(string: PolarConfig.checkoutURL) {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func removeLicenseClicked() {
        onRemoveLicenseClicked?()
    }

    func updateIcon(enabled: Bool) {
        if let button = statusItem?.button {
            button.appearsDisabled = !enabled
        }
    }
}
