import SwiftUI

struct PreferencesWindow: View {
    @AppStorage("selectedPreferenceSection") private var selectedSection: PreferenceSection = .license

    var onShortcutChanged: () -> Void

    var body: some View {
        NavigationSplitView {
            PreferencesSidebar(selection: $selectedSection)
        } detail: {
            Group {
                switch selectedSection {
                case .license:
                    LicensePreferencesView()
                case .shortcuts:
                    ShortcutsPreferencesView(onShortcutChanged: onShortcutChanged)
                }
            }
        }
        .frame(minWidth: 600, minHeight: 400)
    }
}
