import SwiftUI
import Carbon

struct ShortcutsPreferencesView: View {
    @AppStorage("triggerHotkeyKeyCode") private var triggerKeyCode: UInt32 = 3 // F
    @AppStorage("triggerHotkeyModifiers") private var triggerModifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)
    @AppStorage("refreshHotkeyKeyCode") private var refreshKeyCode: UInt32 = 15 // R
    @AppStorage("refreshHotkeyModifiers") private var refreshModifiers: UInt32 = UInt32(cmdKey | shiftKey | optionKey | controlKey)

    var onShortcutChanged: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Keyboard Shortcuts")
                .font(.title2)
                .fontWeight(.semibold)

            VStack(alignment: .leading, spacing: 16) {
                HotkeyRecorderView(
                    label: "Trigger Overlay:",
                    keyCode: $triggerKeyCode,
                    modifiers: $triggerModifiers
                )
                .onChange(of: triggerKeyCode) { _ in onShortcutChanged() }
                .onChange(of: triggerModifiers) { _ in onShortcutChanged() }

                HotkeyRecorderView(
                    label: "Refresh Scan:",
                    keyCode: $refreshKeyCode,
                    modifiers: $refreshModifiers
                )
                .onChange(of: refreshKeyCode) { _ in onShortcutChanged() }
                .onChange(of: refreshModifiers) { _ in onShortcutChanged() }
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
