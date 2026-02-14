import SwiftUI
import ServiceManagement

struct GeneralPreferencesView: View {
    @AppStorage("startAtLogin") private var startAtLogin: Bool = false
    @AppStorage("showMenuBarIcon") private var showMenuBarIcon: Bool = true
    @AppStorage("automaticallyCheckForUpdates") private var automaticallyCheckForUpdates: Bool = true

    var onMenuBarVisibilityChanged: ((Bool) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("General")
                .font(.title2)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 16) {
                Toggle("Start at login", isOn: $startAtLogin)
                    .onChange(of: startAtLogin) { _, newValue in
                        setLoginItemEnabled(newValue)
                    }

                Toggle("Show menu bar icon", isOn: $showMenuBarIcon)
                    .onChange(of: showMenuBarIcon) { _, newValue in
                        onMenuBarVisibilityChanged?(newValue)
                    }

                Toggle("Automatically check for updates", isOn: $automaticallyCheckForUpdates)
            }

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            // Sync with system state
            startAtLogin = isLoginItemEnabled()
        }
    }

    private func setLoginItemEnabled(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                debugLog("Failed to \(enabled ? "enable" : "disable") login item: \(error)")
            }
        }
    }

    private func isLoginItemEnabled() -> Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }
}
