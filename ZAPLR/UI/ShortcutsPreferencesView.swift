import SwiftUI
import Carbon

struct ShortcutsPreferencesView: View {
    @AppStorage("triggerHotkeyKeyCode") private var triggerKeyCodeInt: Int = 3 // F
    @AppStorage("triggerHotkeyModifiers") private var triggerModifiersInt: Int = Int(cmdKey | shiftKey | optionKey | controlKey)
    @AppStorage("refreshHotkeyKeyCode") private var refreshKeyCodeInt: Int = 15 // R
    @AppStorage("refreshHotkeyModifiers") private var refreshModifiersInt: Int = Int(cmdKey | shiftKey | optionKey | controlKey)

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
                    label: "Trigger Overlay:",
                    keyCode: triggerKeyCode,
                    modifiers: triggerModifiers
                )

                HotkeyRecorderView(
                    label: "Refresh Scan:",
                    keyCode: refreshKeyCode,
                    modifiers: refreshModifiers
                )
            }
            .padding()
            .background(Color.gray.opacity(0.05))
            .cornerRadius(8)

            Text("Click Record to set a new shortcut. Press any key combination with modifier keys.")
                .font(.caption)
                .foregroundColor(.secondary)

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
