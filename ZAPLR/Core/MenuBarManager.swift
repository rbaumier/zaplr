import AppKit
import SwiftUI

class MenuBarManager {
    private var statusItem: NSStatusItem?

    var onPreferencesClicked: (() -> Void)?
    var onQuitClicked: (() -> Void)?

    func setup() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "Zaplr")
            button.image?.isTemplate = true
        }

        let menu = NSMenu()

        menu.addItem(NSMenuItem(title: "Preferences...", action: #selector(preferencesClicked), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit Zaplr", action: #selector(quitClicked), keyEquivalent: "q"))

        statusItem?.menu = menu

        // Set target for menu items
        for item in menu.items {
            item.target = self
        }
    }

    @objc private func preferencesClicked() {
        onPreferencesClicked?()
    }

    @objc private func quitClicked() {
        onQuitClicked?()
    }

    func updateIcon(enabled: Bool) {
        if let button = statusItem?.button {
            button.appearsDisabled = !enabled
        }
    }
}
