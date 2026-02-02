import SwiftUI
import Carbon

struct ShortcutsPreferencesView: View {
    @AppStorage("triggerHotkeyKeyCode") private var triggerKeyCodeInt: Int = Int(HotkeyManager.defaultTriggerKeyCode)
    @AppStorage("triggerHotkeyModifiers") private var triggerModifiersInt: Int = Int(HotkeyManager.defaultTriggerModifiers)
    @AppStorage("refreshHotkeyKeyCode") private var refreshKeyCodeInt: Int = Int(HotkeyManager.defaultRefreshKeyCode)
    @AppStorage("refreshHotkeyModifiers") private var refreshModifiersInt: Int = Int(HotkeyManager.defaultRefreshModifiers)

    @State private var activeRecordingId: String? = nil

    var onShortcutChanged: () -> Void

    // Computed properties for conversion
    private var triggerKeyCode: Binding<UInt32> {
        Binding(
            get: { UInt32(triggerKeyCodeInt) },
            set: { triggerKeyCodeInt = Int($0); onShortcutChanged() }
        )
    }

    private var triggerModifiers: Binding<UInt32> {
        Binding(
            get: { UInt32(triggerModifiersInt) },
            set: { triggerModifiersInt = Int($0); onShortcutChanged() }
        )
    }

    private var refreshKeyCode: Binding<UInt32> {
        Binding(
            get: { UInt32(refreshKeyCodeInt) },
            set: { refreshKeyCodeInt = Int($0); onShortcutChanged() }
        )
    }

    private var refreshModifiers: Binding<UInt32> {
        Binding(
            get: { UInt32(refreshModifiersInt) },
            set: { refreshModifiersInt = Int($0); onShortcutChanged() }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Keyboard Shortcuts")
                .font(.title2)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 16) {
                HotkeyRecorderView(
                    id: "trigger",
                    label: "Show search input:",
                    keyCode: triggerKeyCode,
                    modifiers: triggerModifiers,
                    activeRecordingId: $activeRecordingId
                )

                HotkeyRecorderView(
                    id: "refresh",
                    label: "Refresh window scan:",
                    keyCode: refreshKeyCode,
                    modifiers: refreshModifiers,
                    activeRecordingId: $activeRecordingId
                )
            }
            .padding()
            .background(Color.gray.opacity(0.05))
            .clipShape(.rect(cornerRadius: 8))

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
