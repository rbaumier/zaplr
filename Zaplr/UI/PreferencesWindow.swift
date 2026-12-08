import ServiceManagement
import SwiftUI

struct PreferencesWindow: View {
    var onShortcutChanged: () -> Void
    var onMenuBarVisibilityChanged: (Bool) -> Void
    @AppStorage("selectedPreferenceSection") private var selectedTab = "General"

    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralPreferencesView(onMenuBarVisibilityChanged: onMenuBarVisibilityChanged)
                .tabItem { Label("General", systemImage: "gearshape.fill") }
                .tag("General")
            ShortcutsPreferencesView(onShortcutChanged: onShortcutChanged)
                .tabItem { Label("Shortcuts", systemImage: "keyboard.fill") }
                .tag("Shortcuts")
            LicensePreferencesView()
                .tabItem { Label("License", systemImage: "key.fill") }
                .tag("License")
            AboutPreferencesView()
                .tabItem { Label("About", systemImage: "info.circle.fill") }
                .tag("About")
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

    @State private var startsAtLogin = SMAppService.mainApp.status == .enabled
    @AppStorage("showMenuBarIcon") private var showsMenuBarIcon = true
    // Sparkle reads this user default.
    @AppStorage("SUEnableAutomaticChecks") private var checksForUpdates = true

    var body: some View {
        PreferencesPane(title: "General") {
            VStack(alignment: .leading, spacing: 16) {
                Toggle("Start at login", isOn: $startsAtLogin)
                    .onChange(of: startsAtLogin) { _, enabled in
                        do {
                            try enabled ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                        } catch {
                            debugLog("Login item update failed: \(error)")
                        }
                    }
                Toggle("Show menu bar icon", isOn: $showsMenuBarIcon)
                    .onChange(of: showsMenuBarIcon) { _, visible in onMenuBarVisibilityChanged(visible) }
                Toggle("Automatically check for updates", isOn: $checksForUpdates)
            }
        }
    }
}

private struct ShortcutsPreferencesView: View {
    var onShortcutChanged: () -> Void
    @State private var recordingHotkey: Hotkey?

    var body: some View {
        PreferencesPane(title: "Keyboard Shortcuts") {
            VStack(alignment: .leading, spacing: 16) {
                HotkeyRecorderView(hotkey: .trigger, label: "Show search input:", recording: $recordingHotkey, onChange: onShortcutChanged)
                HotkeyRecorderView(hotkey: .refresh, label: "Refresh window scan:", recording: $recordingHotkey, onChange: onShortcutChanged)
            }
            .padding()
            .background(Color.gray.opacity(0.05), in: .rect(cornerRadius: 8))
        }
    }
}

private struct AboutPreferencesView: View {
    private static let supportEmail = "support@zaplr.app"
    @State private var showsCopied = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            VStack(spacing: 16) {
                Image(nsImage: NSImage(named: "logo-zaplr") ?? NSApp.applicationIconImage)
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
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(Self.supportEmail, forType: .string)
                    showsCopied = true
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        showsCopied = false
                    }
                } label: {
                    Label(Self.supportEmail, systemImage: "envelope.fill")
                }
                .buttonStyle(.link)
                if showsCopied {
                    Text("✓ Email copied to clipboard")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
