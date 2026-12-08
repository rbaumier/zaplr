import ServiceManagement
import Sparkle
import SwiftUI

/// Expects a `HotkeyManager` in the environment.
struct PreferencesWindow: View {
    let updater: SPUUpdater
    var onMenuBarVisibilityChanged: (Bool) -> Void

    var body: some View {
        // The window lives for the whole session, so the selected tab persists without storage.
        TabView {
            GeneralPreferencesView(updater: updater, onMenuBarVisibilityChanged: onMenuBarVisibilityChanged)
                .tabItem { Label("General", systemImage: "gearshape.fill") }
            ShortcutsPreferencesView()
                .tabItem { Label("Shortcuts", systemImage: "keyboard.fill") }
            AboutPreferencesView()
                .tabItem { Label("About", systemImage: "info.circle.fill") }
        }
        .frame(width: 500, height: 400)
    }
}

private struct PreferencesPane<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text(title)
                .font(.title2)
                .fontWeight(.semibold)
            content
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct GeneralPreferencesView: View {
    let updater: SPUUpdater
    var onMenuBarVisibilityChanged: (Bool) -> Void

    @State private var loginItemStatus = SMAppService.mainApp.status
    @State private var loginItemError: String?
    @AppStorage(MenuBarManager.visibilityDefaultsKey) private var showsMenuBarIcon = true
    /// Mirrors `updater.automaticallyChecksForUpdates`, which SwiftUI can't observe.
    @State private var checksForUpdates = false

    var body: some View {
        PreferencesPane(title: "General") {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    // A login item waiting for approval reads as on, so it can be withdrawn here.
                    Toggle("Start at login", isOn: Binding(get: { [.enabled, .requiresApproval].contains(loginItemStatus) }, set: setStartsAtLogin))
                    loginItemNotice
                }
                Toggle("Show menu bar icon", isOn: $showsMenuBarIcon)
                    .onChange(of: showsMenuBarIcon) { _, visible in onMenuBarVisibilityChanged(visible) }
                // Only the updater's setter reschedules Sparkle's timer; writing its user default does not.
                Toggle("Automatically check for updates", isOn: Binding(get: { checksForUpdates }, set: { checks in
                    updater.automaticallyChecksForUpdates = checks
                    checksForUpdates = checks
                }))
            }
        }
        .onAppear { checksForUpdates = updater.automaticallyChecksForUpdates }
        // The user can change the login item in System Settings, and Sparkle the update setting (its permission
        // prompt), while this window stays open.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            loginItemStatus = SMAppService.mainApp.status
            checksForUpdates = updater.automaticallyChecksForUpdates
        }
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

private struct ShortcutsPreferencesView: View {
    @State private var recordingHotkey: Hotkey?

    var body: some View {
        PreferencesPane(title: "Keyboard Shortcuts") {
            VStack(alignment: .leading, spacing: 16) {
                HotkeyRecorderView(hotkey: .trigger, label: "Show search input", recording: $recordingHotkey)
                HotkeyRecorderView(hotkey: .inputFilter, label: "Show input fields only", recording: $recordingHotkey)
            }
            .padding()
            .background(Color.gray.opacity(0.05), in: .rect(cornerRadius: 8))
        }
    }
}

private struct AboutPreferencesView: View {
    private static let issuesURL = URL(string: "https://github.com/rbaumier/zaplr/issues")!
    private static func info(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "?" }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            VStack(spacing: 16) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 80, height: 80)
                Text("Zaplr")
                    .font(.title)
                    .fontWeight(.bold)
                // Two builds can share a marketing version; the build number tells them apart.
                Text("Version \(Self.info("CFBundleShortVersionString")) (\(Self.info("CFBundleVersion")))")
                    .foregroundStyle(.secondary)
            }
            Divider().padding(.horizontal, 60)
            VStack(spacing: 12) {
                Text("Support").font(.headline)
                Link(destination: Self.issuesURL) {
                    Label("Report an issue on GitHub", systemImage: "exclamationmark.bubble.fill")
                }
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
