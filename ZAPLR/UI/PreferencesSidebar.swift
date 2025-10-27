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
