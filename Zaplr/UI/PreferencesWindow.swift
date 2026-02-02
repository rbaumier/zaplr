import SwiftUI

enum PreferenceSection: String, CaseIterable, Identifiable {
    case general = "General"
    case shortcuts = "Shortcuts"
    case license = "License"
    case about = "About"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .general: return "gearshape.fill"
        case .shortcuts: return "keyboard.fill"
        case .license: return "key.fill"
        case .about: return "info.circle.fill"
        }
    }
}

struct PreferencesWindow: View {
    @AppStorage("selectedPreferenceSection") private var selectedSection: PreferenceSection = .general

    var onShortcutChanged: () -> Void
    var onMenuBarVisibilityChanged: ((Bool) -> Void)?

    var body: some View {
        TabView(selection: $selectedSection) {
            GeneralPreferencesView(onMenuBarVisibilityChanged: onMenuBarVisibilityChanged)
                .tabItem {
                    Label(PreferenceSection.general.rawValue, systemImage: PreferenceSection.general.icon)
                }
                .tag(PreferenceSection.general)

            ShortcutsPreferencesView(onShortcutChanged: onShortcutChanged)
                .tabItem {
                    Label(PreferenceSection.shortcuts.rawValue, systemImage: PreferenceSection.shortcuts.icon)
                }
                .tag(PreferenceSection.shortcuts)

            LicensePreferencesView()
                .tabItem {
                    Label(PreferenceSection.license.rawValue, systemImage: PreferenceSection.license.icon)
                }
                .tag(PreferenceSection.license)

            AboutPreferencesView()
                .tabItem {
                    Label(PreferenceSection.about.rawValue, systemImage: PreferenceSection.about.icon)
                }
                .tag(PreferenceSection.about)
        }
        .frame(width: 500, height: 400)
    }
}
