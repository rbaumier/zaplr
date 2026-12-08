import ServiceManagement
import SwiftUI

/// Expects a `HotkeyManager` in the environment.
struct PreferencesWindow: View {
    var onMenuBarVisibilityChanged: (Bool) -> Void

    var body: some View {
        // The window lives for the whole session, so the selected tab persists without storage.
        TabView {
            GeneralPreferencesView(onMenuBarVisibilityChanged: onMenuBarVisibilityChanged)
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
    var onMenuBarVisibilityChanged: (Bool) -> Void

    @State private var loginItemStatus = SMAppService.mainApp.status
    @State private var loginItemError: String?
    @AppStorage(MenuBarManager.visibilityDefaultsKey) private var showsMenuBarIcon = true
    // Sparkle reads this user default.
    @AppStorage("SUEnableAutomaticChecks") private var checksForUpdates = true

    var body: some View {
        PreferencesPane(title: "General") {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Start at login", isOn: Binding(get: { loginItemStatus == .enabled }, set: setStartsAtLogin))
                    loginItemNotice
                }
                Toggle("Show menu bar icon", isOn: $showsMenuBarIcon)
                    .onChange(of: showsMenuBarIcon) { _, visible in onMenuBarVisibilityChanged(visible) }
                Toggle("Automatically check for updates", isOn: $checksForUpdates)
            }
        }
        // The user can change the login item in System Settings while this window stays open.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            loginItemStatus = SMAppService.mainApp.status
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
    private static let supportEmail = "support@zaplr.app"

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
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                    .foregroundStyle(.secondary)
            }
            Divider().padding(.horizontal, 60)
            VStack(spacing: 12) {
                Text("Support").font(.headline)
                Link(destination: URL(string: "mailto:\(Self.supportEmail)")!) {
                    Label(Self.supportEmail, systemImage: "envelope.fill")
                }
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
