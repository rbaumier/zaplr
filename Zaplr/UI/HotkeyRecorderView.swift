import Carbon
import SwiftUI

/// Click, then press a key with ⌘, ⌃ or ⌥. Escape cancels; the cross resets to the default.
struct HotkeyRecorderView: View {
    let hotkey: Hotkey
    let label: String
    /// The row currently recording; starting a row stops the others.
    @Binding var recording: Hotkey?

    @Environment(HotkeyManager.self) private var hotkeys
    @State private var binding: KeyBinding
    /// Why the last change was refused.
    @State private var problem: String?
    @State private var monitor: Any?

    init(hotkey: Hotkey, label: String, recording: Binding<Hotkey?>) {
        self.hotkey = hotkey
        self.label = label
        _recording = recording
        _binding = State(initialValue: hotkey.binding())
    }

    private var isRecording: Bool { recording == hotkey }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(label):").frame(width: 160, alignment: .leading)
                HStack(spacing: 8) {
                    Button { if !isRecording { startRecording() } } label: {
                        Text(isRecording ? "Press keys…" : Self.format(binding))
                            .font(.system(size: 16, design: .monospaced))
                            .tracking(isRecording ? 0 : 2)
                            .frame(minWidth: 150, alignment: .leading)
                            .padding(8)
                            .background(Color.gray.opacity(0.1), in: .rect(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(label) shortcut")
                    .accessibilityValue(isRecording ? "Recording" : Self.format(binding))
                    if isRecording {
                        Button("⎋", action: stopRecording)
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                            .help("Cancel (ESC)")
                            .accessibilityLabel("Cancel recording")
                    } else if binding != hotkey.defaultBinding {
                        Button(action: resetToDefault) {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("Reset to default")
                        .accessibilityLabel("Reset to default")
                    }
                }
            }
            if let problem {
                Text(problem)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.leading, 168)
            }
        }
        .onChange(of: recording) { _, current in
            if current != hotkey { removeMonitor() }
        }
        // The local monitor only sees keys sent to Zaplr: leaving it would keep every hotkey off.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in stopRecording() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in stopRecording() }
        .onDisappear(perform: stopRecording)
    }

    /// Only one Zaplr hotkey can fire for a given combination.
    private func isUsedByAnotherHotkey(_ candidate: KeyBinding) -> Bool {
        Hotkey.allCases.contains { $0 != hotkey && $0.binding() == candidate }
    }

    private func resetToDefault() {
        guard !isUsedByAnotherHotkey(hotkey.defaultBinding) else {
            problem = "The default is used by another Zaplr shortcut."
            return
        }
        problem = nil
        hotkey.save(nil)
        binding = hotkey.binding()
        // Another row may be recording; it re-registers the hotkeys when it stops.
        if recording == nil { hotkeys.registerAll() }
    }

    private func startRecording() {
        problem = nil
        recording = hotkey
        hotkeys.unregisterAll()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stopRecording()
                return nil
            }
            let modifiers = event.modifierFlags.carbonModifiers
            guard Hotkey.isUsable(modifiers: modifiers) else { return nil }
            record(KeyBinding(keyCode: UInt32(event.keyCode), modifiers: modifiers))
            return nil
        }
    }

    /// Keeps recording when another Zaplr hotkey has the combination; restores the previous binding when macOS refuses it.
    private func record(_ candidate: KeyBinding) {
        guard !isUsedByAnotherHotkey(candidate) else {
            problem = "Already used by another Zaplr shortcut."
            return
        }
        let previous = hotkey.storedBinding()
        hotkey.save(candidate)
        removeMonitor()
        recording = nil
        if hotkeys.registerAll().contains(hotkey) {
            hotkey.save(previous)
            hotkeys.registerAll()
            problem = "Unavailable: another app uses this shortcut."
        }
        binding = hotkey.binding()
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

    @MainActor
    static func format(_ binding: KeyBinding) -> String {
        let symbols = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
            .filter { binding.modifiers & UInt32($0.0) != 0 }
            .map(\.1)
            .joined()
        let key = specialKeyNames[binding.keyCode] ?? KeyboardLayout.character(for: binding.keyCode) ?? "Key\(binding.keyCode)"
        return "\(symbols) \(key)"
    }

    /// Keys whose layout translation is invisible or a control character.
    private static let specialKeyNames: [UInt32: String] = [
        kVK_Return: "Return", kVK_Tab: "Tab", kVK_Space: "Space", kVK_Delete: "Delete", kVK_Escape: "Escape",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_DownArrow: "↓", kVK_UpArrow: "↑",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
    ].reduce(into: [:]) { $0[UInt32($1.key)] = $1.value }
}

extension NSEvent.ModifierFlags {
    var carbonModifiers: UInt32 {
        [(NSEvent.ModifierFlags.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
            .filter { contains($0.0) }
            .reduce(0) { $0 | UInt32($1.1) }
    }
}
