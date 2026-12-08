import Carbon
import SwiftUI

/// Click, then press a key with ⌘, ⌃ or ⌥. Escape cancels; the cross resets to the default.
struct HotkeyRecorderView: View {
    let hotkey: Hotkey
    let label: String
    /// The row currently recording; starting a row stops the others.
    @Binding var recording: Hotkey?
    /// Turns the registered hotkeys off while recording and back on (with the new bindings) afterwards.
    var setHotkeysEnabled: (Bool) -> Void

    @State private var binding: (keyCode: UInt32, modifiers: UInt32)
    @State private var monitor: Any?

    init(hotkey: Hotkey, label: String, recording: Binding<Hotkey?>, setHotkeysEnabled: @escaping (Bool) -> Void) {
        self.hotkey = hotkey
        self.label = label
        _recording = recording
        self.setHotkeysEnabled = setHotkeysEnabled
        _binding = State(initialValue: hotkey.binding())
    }

    private var isRecording: Bool { recording == hotkey }
    private var isDefault: Bool { binding == (hotkey.defaultKeyCode, hotkey.defaultModifiers) }

    var body: some View {
        HStack {
            Text(label).frame(width: 160, alignment: .leading)
            HStack(spacing: 8) {
                Text(isRecording ? "Press keys..." : Self.format(keyCode: binding.keyCode, modifiers: binding.modifiers))
                    .font(.system(size: 16, design: .monospaced))
                    .tracking(isRecording ? 0 : 2)
                    .frame(minWidth: 150, alignment: .leading)
                    .padding(8)
                    .background(Color.gray.opacity(0.1), in: .rect(cornerRadius: 6))
                    .onTapGesture { if !isRecording { startRecording() } }
                if isRecording {
                    Button("⎋", action: stopRecording)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help("Cancel (ESC)")
                } else if !isDefault {
                    Button(action: resetToDefault) {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Reset to default")
                }
            }
        }
        .onChange(of: recording) { _, current in
            if current != hotkey { removeMonitor() }
        }
        .onDisappear(perform: stopRecording)
    }

    private func resetToDefault() {
        UserDefaults.standard.removeObject(forKey: hotkey.keyCodeDefaultsKey)
        UserDefaults.standard.removeObject(forKey: hotkey.modifiersDefaultsKey)
        binding = hotkey.binding()
        // Another row may be recording; it re-enables the hotkeys when it stops.
        if recording == nil { setHotkeysEnabled(true) }
    }

    private func startRecording() {
        recording = hotkey
        setHotkeysEnabled(false)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            let modifiers = event.modifierFlags.carbonModifiers
            guard Hotkey.isUsable(modifiers: modifiers) else { return nil }
            UserDefaults.standard.set(Int(event.keyCode), forKey: hotkey.keyCodeDefaultsKey)
            UserDefaults.standard.set(Int(modifiers), forKey: hotkey.modifiersDefaultsKey)
            binding = hotkey.binding()
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        removeMonitor()
        guard isRecording else { return }
        recording = nil
        setHotkeysEnabled(true)
    }

    private func removeMonitor() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }

    @MainActor
    static func format(keyCode: UInt32, modifiers: UInt32) -> String {
        let symbols = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
            .filter { modifiers & UInt32($0.0) != 0 }
            .map(\.1)
            .joined()
        let key = specialKeyNames[keyCode] ?? KeyboardLayout.character(for: keyCode) ?? "Key\(keyCode)"
        return "\(symbols) \(key)"
    }

    /// Keys whose layout translation is invisible or a control character.
    private static let specialKeyNames: [UInt32: String] = [
        36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 53: "Escape",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
    ]
}

extension NSEvent.ModifierFlags {
    var carbonModifiers: UInt32 {
        [(NSEvent.ModifierFlags.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
            .filter { contains($0.0) }
            .reduce(0) { $0 | UInt32($1.1) }
    }
}
