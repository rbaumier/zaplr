import SwiftUI

struct PreferencesWindow: View {
    @AppStorage("selectedPreferenceSection") private var selectedSection: PreferenceSection = .shortcuts

    var onShortcutChanged: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Custom tab bar
            HStack(spacing: 0) {
                Spacer()
                ForEach([PreferenceSection.shortcuts, PreferenceSection.license], id: \.self) { section in
                    Button(action: {
                        selectedSection = section
                    }) {
                        VStack(spacing: 4) {
                            Image(systemName: section.icon)
                                .font(.system(size: 18))
                            Text(section.rawValue)
                                .font(.system(size: 11))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(selectedSection == section ? Color.accentColor.opacity(0.1) : Color.clear)
                        .foregroundColor(selectedSection == section ? .accentColor : .secondary)
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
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
