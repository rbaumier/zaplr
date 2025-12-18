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
    var onCheckForUpdatesClicked: (() -> Void)?

    func setup() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            // Load from Assets.xcassets - automatically selects @2x/@3x for Retina
            if let image = NSImage(named: "menubar-icon") {
                // Set size to 16x16 points for better visual balance in menu bar
                image.size = NSSize(width: 16, height: 16)
                button.image = image
                button.image?.isTemplate = true
            } else {
                // Fallback to text-based icon if image not found
                let image = NSImage(size: NSSize(width: 18, height: 18))
                image.lockFocus()

                let textAttributes: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 16, weight: .bold),
                    .foregroundColor: NSColor.controlTextColor
                ]

                let text = "Z"
                let textSize = text.size(withAttributes: textAttributes)
                let textRect = NSRect(
                    x: (18 - textSize.width) / 2,
                    y: (18 - textSize.height) / 2 - 1,
                    width: textSize.width,
                    height: textSize.height
                )

                text.draw(in: textRect, withAttributes: textAttributes)
                image.unlockFocus()

                button.image = image
                button.image?.isTemplate = true
            }
        }

        updateMenu()
    }

    func setVisible(_ visible: Bool) {
        if visible {
            if statusItem == nil {
                setup()
            }
        } else {
            if let statusItem = statusItem {
                NSStatusBar.system.removeStatusItem(statusItem)
                self.statusItem = nil
            }
        }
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

        // Check for Updates
        menu.addItem(NSMenuItem(title: "Check for Updates...", action: #selector(checkForUpdatesClicked), keyEquivalent: ""))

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

    @objc private func checkForUpdatesClicked() {
        onCheckForUpdatesClicked?()
    }

    func updateIcon(enabled: Bool) {
        if let button = statusItem?.button {
            button.appearsDisabled = !enabled
        }
    }
}
