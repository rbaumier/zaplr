import Carbon
import SwiftUI

/// Click, then press a key with at least one modifier. Escape cancels; the cross resets to the default.
struct HotkeyRecorderView: View {
    let hotkey: Hotkey
    let label: String
    @Binding var recording: Hotkey?
    var onChange: () -> Void

    @AppStorage private var keyCode: Int
    @AppStorage private var modifiers: Int
    @State private var monitor: Any?

    init(hotkey: Hotkey, label: String, recording: Binding<Hotkey?>, onChange: @escaping () -> Void) {
        self.hotkey = hotkey
        self.label = label
        _recording = recording
        self.onChange = onChange
        _keyCode = AppStorage(wrappedValue: Int(hotkey.defaultKeyCode), hotkey.keyCodeDefaultsKey)
        _modifiers = AppStorage(wrappedValue: Int(hotkey.defaultModifiers), hotkey.modifiersDefaultsKey)
    }

    private var isRecording: Bool { recording == hotkey }

    var body: some View {
        HStack {
            Text(label).frame(width: 160, alignment: .leading)
            HStack(spacing: 8) {
                Text(isRecording ? "Press keys..." : keyCode == 0 ? "Record" : Self.format(keyCode: UInt32(keyCode), modifiers: UInt32(modifiers)))
                    .font(.system(size: 16, design: .monospaced))
                    .tracking(isRecording || keyCode == 0 ? 0 : 2)
                    .frame(minWidth: 150, alignment: .leading)
                    .padding(8)
                    .background(Color.gray.opacity(0.1), in: .rect(cornerRadius: 6))
                    .onTapGesture { if !isRecording { startRecording() } }
                if isRecording {
                    Button("⎋", action: stopRecording)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help("Cancel (ESC)")
                } else if keyCode != 0 {
                    Button {
                        save(keyCode: 0, modifiers: 0)
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear shortcut")
                }
            }
        }
        .onDisappear(perform: stopRecording)
    }

    private func save(keyCode: Int, modifiers: Int) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        onChange()
    }

    private func startRecording() {
        recording = hotkey
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            let modifiers = event.modifierFlags.carbonModifiers
            // A bare key would hijack normal typing.
            guard modifiers != 0 else { return nil }
            save(keyCode: Int(event.keyCode), modifiers: Int(modifiers))
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if isRecording { recording = nil }
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }

    static func format(keyCode: UInt32, modifiers: UInt32) -> String {
        let symbols = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
            .filter { modifiers & UInt32($0.0) != 0 }
            .map(\.1)
            .joined()
        return "\(symbols) \(keyNames[keyCode] ?? "Key\(keyCode)")"
    }

    private static let keyNames: [UInt32: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E",
        15: "R", 16: "Y", 17: "T", 31: "O", 32: "U", 34: "I", 35: "P", 37: "L", 38: "J", 40: "K", 45: "N", 46: "M",
        36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 53: "Escape",
    ]
}

extension NSEvent.ModifierFlags {
    var carbonModifiers: UInt32 {
        [(NSEvent.ModifierFlags.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
            .filter { contains($0.0) }
            .reduce(0) { $0 | UInt32($1.1) }
    }
}
