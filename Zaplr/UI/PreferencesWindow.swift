import ServiceManagement
import Sparkle
import SwiftUI

/// Expects a `HotkeyManager` in the environment.
struct PreferencesWindow: View {
    let updater: SPUUpdater
    var onMenuBarVisibilityChanged: (Bool) -> Void

    private static let websiteURL = URL(string: "https://zaplr.app")!
    private static let issuesURL = URL(string: "https://github.com/rbaumier/zaplr/issues")!
    private static func info(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "?" }

    @State private var recordingHotkey: Hotkey?
    @State private var loginItemStatus = SMAppService.mainApp.status
    @State private var loginItemError: String?
    @AppStorage(MenuBarManager.visibilityDefaultsKey) private var showsMenuBarIcon = true
    /// Mirrors `updater.automaticallyChecksForUpdates`, which SwiftUI can't observe.
    @State private var checksForUpdates = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.bottom, 20)
            Text("Shortcuts")
                .font(.caption.weight(.semibold))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
                .padding(.bottom, 8)
            VStack(spacing: 10) {
                HotkeyRecorderView(hotkey: .trigger, label: "Search clickable elements", recording: $recordingHotkey)
                HotkeyRecorderView(hotkey: .inputFilter, label: "Search input fields only", recording: $recordingHotkey)
            }
            Divider().padding(.vertical, 18)
            options
        }
        .padding(24)
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { checksForUpdates = updater.automaticallyChecksForUpdates }
        // The user can change the login item in System Settings, and Sparkle the update setting (its permission
        // prompt), while this window stays open.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            loginItemStatus = SMAppService.mainApp.status
            checksForUpdates = updater.automaticallyChecksForUpdates
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("Zaplr").font(.headline)
                // Two builds can share a marketing version; the build number tells them apart.
                Text("Version \(Self.info("CFBundleShortVersionString")) (\(Self.info("CFBundleVersion")))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Link("zaplr.app", destination: Self.websiteURL)
                Link("Report an issue…", destination: Self.issuesURL)
            }
            .font(.caption)
        }
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 8) {
            // A login item waiting for approval reads as on, so it can be withdrawn here.
            Toggle("Launch Zaplr at login", isOn: Binding(get: { [.enabled, .requiresApproval].contains(loginItemStatus) }, set: setStartsAtLogin))
            loginItemNotice
            Toggle("Show Zaplr in the menu bar", isOn: $showsMenuBarIcon)
                .onChange(of: showsMenuBarIcon) { _, visible in onMenuBarVisibilityChanged(visible) }
            // Only the updater's setter reschedules Sparkle's timer; writing its user default does not.
            Toggle("Check for updates automatically", isOn: Binding(get: { checksForUpdates }, set: { checks in
                updater.automaticallyChecksForUpdates = checks
                checksForUpdates = checks
            }))
        }
        .toggleStyle(.checkbox)
    }

    @ViewBuilder private var loginItemNotice: some View {
        if loginItemStatus == .requiresApproval {
            HStack {
                Text("macOS needs your approval in System Settings › Login Items.")
                Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
            }
            .font(.caption)
        } else if let loginItemError {
            Text(loginItemError)
                .font(.caption)
                .foregroundStyle(.red)
        }
    }

    private func setStartsAtLogin(_ enabled: Bool) {
        do {
            try enabled ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
            loginItemError = nil
        } catch {
            debugLog("Login item update failed: \(error)")
            loginItemError = "Couldn't update the login item: \(error.localizedDescription)"
        }
        // The toggle shows what macOS actually did, so a failed change reverts it.
        loginItemStatus = SMAppService.mainApp.status
    }
}
