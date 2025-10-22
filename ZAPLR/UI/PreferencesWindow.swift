import SwiftUI

struct PreferencesWindow: View {
    @AppStorage("selectedPreferenceSection") private var selectedSection: PreferenceSection = .shortcuts

    var onShortcutChanged: () -> Void

    var body: some View {
        TabView(selection: $selectedSection) {
            ShortcutsPreferencesView(onShortcutChanged: onShortcutChanged)
                .tabItem {
                    Image(systemName: "keyboard.fill")
                    Text("Shortcuts")
                }
                .tag(PreferenceSection.shortcuts)

            LicensePreferencesView()
                .tabItem {
                    Image(systemName: "key.fill")
                    Text("License")
                }
                .tag(PreferenceSection.license)
        }
        .frame(width: 500, height: 300)
    }
}
