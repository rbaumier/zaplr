import SwiftUI

struct PreferencesWindow: View {
    @AppStorage("selectedPreferenceSection") private var selectedSection: PreferenceSection = .general

    var onShortcutChanged: () -> Void
    var onMenuBarVisibilityChanged: ((Bool) -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            // Custom tab bar
            HStack(spacing: 8) {
                ForEach([PreferenceSection.general, PreferenceSection.shortcuts, PreferenceSection.license, PreferenceSection.about], id: \.self) { section in
                    VStack(spacing: 4) {
                        Image(systemName: section.icon)
                            .font(.system(size: 18))
                        Text(section.rawValue)
                            .font(.system(size: 11))
                    }
                    .frame(width: 80, height: 50)
                    .background(selectedSection == section ? Color.accentColor.opacity(0.1) : Color.clear)
                    .foregroundColor(selectedSection == section ? .accentColor : .secondary)
                    .cornerRadius(6)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedSection = section
                    }
                }
                Spacer()
            }
            .padding(.leading, 12)
            .padding(.top, 8)

            Divider()

            // Content
            Group {
                switch selectedSection {
                case .general:
                    GeneralPreferencesView(onMenuBarVisibilityChanged: onMenuBarVisibilityChanged)
                case .shortcuts:
                    ShortcutsPreferencesView(onShortcutChanged: onShortcutChanged)
                case .license:
                    LicensePreferencesView()
                case .about:
                    AboutPreferencesView()
                }
            }
        }
        .frame(width: 500, height: 400)
    }
}
