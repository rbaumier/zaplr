import SwiftUI

enum PreferenceSection: String, CaseIterable, Identifiable {
    case shortcuts = "Shortcuts"
    case license = "License"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .license: return "key.fill"
        case .shortcuts: return "keyboard.fill"
        }
    }
}

struct PreferencesSidebar: View {
    @Binding var selection: PreferenceSection

    var body: some View {
        List(PreferenceSection.allCases, selection: $selection) { section in
            Label(section.rawValue, systemImage: section.icon)
                .tag(section)
        }
        .listStyle(.sidebar)
        .frame(minWidth: 180)
    }
}
