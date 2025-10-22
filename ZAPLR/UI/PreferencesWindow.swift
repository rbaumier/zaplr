import SwiftUI

struct PreferencesWindow: View {
    @AppStorage("selectedPreferenceSection") private var selectedSection: PreferenceSection = .shortcuts

    var onShortcutChanged: () -> Void

    var body: some View {
        TabView(selection: $selectedSection) {
            ShortcutsPreferencesView(onShortcutChanged: onShortcutChanged)
                .tabItem {
                    Label("Shortcuts", systemImage: "keyboard")
                }
                .tag(PreferenceSection.shortcuts)

            LicensePreferencesView()
                .tabItem {
                    Label("License", systemImage: "key.fill")
                }
                .tag(PreferenceSection.license)
        }
        .frame(width: 500, height: 300)
    }
}
