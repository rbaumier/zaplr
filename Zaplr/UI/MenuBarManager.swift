import AppKit

/// The status bar item and its menu.
@MainActor
final class MenuBarManager: NSObject {
    /// Bool user default, true when absent (registered at launch).
    static let visibilityDefaultsKey = "showMenuBarIcon"

    private let onPreferences: () -> Void
    private let onCheckForUpdates: () -> Void
    private var statusItem: NSStatusItem?

    init(onPreferences: @escaping () -> Void, onCheckForUpdates: @escaping () -> Void) {
        self.onPreferences = onPreferences
        self.onCheckForUpdates = onCheckForUpdates
    }

    func setVisible(_ visible: Bool) {
        if visible, statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            // The asset is 18 pt and already template-rendered.
            let image = NSImage(named: "menubar-icon")
            image?.size = NSSize(width: 16, height: 16)
            item.button?.image = image
            item.menu = makeMenu()
            statusItem = item
        } else if !visible, let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(item("Check for Updates…", #selector(checkForUpdates)))
        menu.addItem(item("Settings…", #selector(preferences), key: ","))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Zaplr", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        return menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func preferences() { onPreferences() }
    @objc private func checkForUpdates() { onCheckForUpdates() }
}
