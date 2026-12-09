import Carbon
import SwiftUI

/// Click, then press a key with ⌃ or ⌥. Escape or a second click cancels; Reset restores the default.
struct HotkeyRecorderView: View {
    let hotkey: Hotkey
    let label: String
    /// The row currently recording; starting a row stops the others.
    @Binding var recording: Hotkey?

    @Environment(HotkeyManager.self) private var hotkeys
    /// Why the last change was refused.
    @State private var rejection: Hotkey.Rejection?
    @State private var monitor: Any?

    private var isRecording: Bool { recording == hotkey }
    /// What was registered, so a layout change or a refusal shows here.
    private var binding: KeyBinding { hotkeys.bindings[hotkey] ?? hotkey.binding() }
    private var problem: String? {
        rejection?.message ?? (hotkeys.refused.contains(hotkey) ? "Not active: macOS refused this shortcut. Choose another one." : nil)
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                if let problem {
                    Text(problem)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            Spacer()
            if !isRecording, hotkey.storedBinding() != nil {
                Button("Reset") { rejection = hotkeys.rebind(hotkey, to: nil) }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .help("Reset to default")
            }
            // A second click cancels, like Escape.
            Button { isRecording ? stopRecording() : startRecording() } label: {
                HStack(spacing: 4) {
                    if isRecording {
                        Keycap(text: "Press keys…", isRecording: true)
                    } else {
                        ForEach(Self.keys(binding), id: \.self) { Keycap(text: $0, isRecording: false) }
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(label) shortcut")
            .accessibilityValue(isRecording ? "Recording" : Self.keys(binding).joined())
        }
        .onChange(of: recording) { _, current in
            if current != hotkey { removeMonitor() }
        }
        // The local monitor only sees keys sent to Zaplr: leaving it would keep every hotkey off.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in stopRecording() }
        // Settings is the key window while recording; the overlay panel taking key must not inherit the monitor.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stopRecording() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in stopRecording() }
        .onDisappear(perform: stopRecording)
    }

    private func startRecording() {
        rejection = nil
        recording = hotkey
        hotkeys.suspend()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
                return nil
            }
            let modifiers = event.modifierFlags.carbonModifiers
            // A bare or ⇧ key is the start of a chord: keep listening.
            guard Hotkey.isUsable(modifiers: modifiers) else { return nil }
            // A rejected combination keeps the recording going.
            rejection = hotkeys.rebind(hotkey, to: KeyBinding(keyCode: UInt32(event.keyCode), modifiers: modifiers))
            if rejection == nil { stopRecording() }
            return nil
        }
    }

    private func stopRecording() {
        removeMonitor()
        guard isRecording else { return }
        recording = nil
        hotkeys.registerAll()
    }

    private func removeMonitor() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }

    /// One keycap each: the modifiers in macOS order, then the key.
    @MainActor
    static func keys(_ binding: KeyBinding) -> [String] {
        let modifiers = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
            .filter { binding.modifiers & UInt32($0.0) != 0 }
            .map(\.1)
        let key = specialKeyNames[binding.keyCode] ?? KeyboardLayout.character(for: binding.keyCode) ?? "Key\(binding.keyCode)"
        return modifiers + [key]
    }

    /// Keys whose layout translation is invisible or a control character.
    private static let specialKeyNames: [UInt32: String] = [
        kVK_Return: "Return", kVK_Tab: "Tab", kVK_Space: "Space", kVK_Delete: "Delete", kVK_Escape: "Escape",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_DownArrow: "↓", kVK_UpArrow: "↑",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
    ].reduce(into: [:]) { $0[UInt32($1.key)] = $1.value }
}

private struct Keycap: View {
    let text: String
    let isRecording: Bool

    var body: some View {
        Text(text)
            .font(.system(size: isRecording ? 13 : 15, weight: .medium))
            .foregroundStyle(isRecording ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
            .padding(.horizontal, 8)
            .frame(minWidth: 32, minHeight: 32)
            .background(Color(nsColor: .controlBackgroundColor), in: .rect(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(isRecording ? AnyShapeStyle(.tint) : AnyShapeStyle(.separator), lineWidth: isRecording ? 1.5 : 0.5))
            .shadow(color: .black.opacity(0.12), radius: 0, y: 2)
    }
}

extension NSEvent.ModifierFlags {
    var carbonModifiers: UInt32 {
        [(NSEvent.ModifierFlags.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
            .filter { contains($0.0) }
            .reduce(0) { $0 | UInt32($1.1) }
    }
}
