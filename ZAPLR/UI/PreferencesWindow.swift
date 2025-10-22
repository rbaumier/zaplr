import SwiftUI

struct PreferencesWindow: View {
    @AppStorage("selectedPreferenceSection") private var selectedSection: PreferenceSection = .shortcuts

    var onShortcutChanged: () -> Void

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            PreferencesSidebar(selection: $selectedSection)
                .navigationSplitViewColumnWidth(min: 180, ideal: 180, max: 180)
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
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 600, minHeight: 400)
    }
}
