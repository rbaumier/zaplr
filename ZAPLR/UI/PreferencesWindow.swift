import SwiftUI

struct PreferencesWindow: View {
    @AppStorage("selectedPreferenceSection") private var selectedSection: PreferenceSection = .shortcuts

    var onShortcutChanged: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Custom tab bar
            HStack(spacing: 0) {
                ForEach([PreferenceSection.shortcuts, PreferenceSection.license], id: \.self) { section in
                    Button(action: {
                        selectedSection = section
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: section.icon)
                                .font(.system(size: 14))
                            Text(section.rawValue)
                                .font(.system(size: 13))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(selectedSection == section ? Color.accentColor.opacity(0.1) : Color.clear)
                        .foregroundColor(selectedSection == section ? .accentColor : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 8)

            Divider()

            // Content
            Group {
                switch selectedSection {
                case .shortcuts:
                    ShortcutsPreferencesView(onShortcutChanged: onShortcutChanged)
                case .license:
                    LicensePreferencesView()
                }
            }
        }
        .frame(width: 500, height: 300)
    }
}
