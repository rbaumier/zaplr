import SwiftUI
import Carbon

struct HotkeyRecorderView: View {
    let id: String
    let label: String
    @Binding var keyCode: UInt32
    @Binding var modifiers: UInt32
    @Binding var activeRecordingId: String?

    @State private var eventMonitor: Any?

    private var isRecording: Bool {
        activeRecordingId == id
    }

    var body: some View {
        HStack {
            Text(label)
                .frame(width: 160, alignment: .leading)

            HStack(spacing: 8) {
                Text(displayString)
                    .font(.system(size: 16, design: .monospaced))
                    .tracking(isRecording || keyCode == 0 ? 0 : 2) // Espace seulement pour les shortcuts
                    .frame(minWidth: 150, alignment: .leading)
                    .padding(8)
                    .background(Color.gray.opacity(0.1))
                    .clipShape(.rect(cornerRadius: 6))
                    .onTapGesture {
                        if !isRecording {
                            startRecording()
                        }
                    }

                if isRecording {
                    Button(action: stopRecording) {
                        Text("⎋")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Cancel (ESC)")
                } else if keyCode != 0 {
                    Button(action: clearHotkey) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .help("Clear shortcut")
                }
            }
        }
        .onDisappear {
            if let monitor = eventMonitor {
                NSEvent.removeMonitor(monitor)
                eventMonitor = nil
            }
        }
    }

    private var displayString: String {
        if isRecording {
            return "Press keys..."
        }
        if keyCode == 0 {
            return "Record"
        }
        return formatHotkey(keyCode: keyCode, modifiers: modifiers)
    }

    private func clearHotkey() {
        keyCode = 0
        modifiers = 0
    }

    private func formatHotkey(keyCode: UInt32, modifiers: UInt32) -> String {
        var modifierSymbols = ""

        if modifiers & UInt32(controlKey) != 0 { modifierSymbols += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { modifierSymbols += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { modifierSymbols += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { modifierSymbols += "⌘" }

        // Convert keyCode to character
        let keyChar = keyCodeToString(keyCode)

        // Return with larger modifiers
        return modifierSymbols + " " + keyChar
    }

    private func keyCodeToString(_ code: UInt32) -> String {
        // Map common keycodes to characters
        switch code {
        case 0: return "A"
        case 1: return "S"
        case 2: return "D"
        case 3: return "F"
        case 4: return "H"
        case 5: return "G"
        case 6: return "Z"
        case 7: return "X"
        case 8: return "C"
        case 9: return "V"
        case 11: return "B"
        case 12: return "Q"
        case 13: return "W"
        case 14: return "E"
        case 15: return "R"
        case 16: return "Y"
        case 17: return "T"
        case 31: return "O"
        case 32: return "U"
        case 34: return "I"
        case 35: return "P"
        case 37: return "L"
        case 38: return "J"
        case 40: return "K"
        case 45: return "N"
        case 46: return "M"
        case 49: return "Space"
        case 36: return "Return"
        case 48: return "Tab"
        case 51: return "Delete"
        case 53: return "Escape"
        default: return "Key\(code)"
        }
    }

    private func startRecording() {
        activeRecordingId = id

        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Handle ESC to cancel
            if event.keyCode == 53 {
                self.stopRecording()
                return nil
            }

            let newKeyCode = UInt32(event.keyCode)
            let newModifiers = event.modifierFlags.carbonModifiers

            // Validation: must have at least one modifier
            guard newModifiers != 0 else {
                return nil // Silent rejection, stay recording
            }

            // Update the bindings
            self.keyCode = newKeyCode
            self.modifiers = newModifiers

            self.stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if activeRecordingId == id {
            activeRecordingId = nil
        }
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}

extension NSEvent.ModifierFlags {
    var carbonModifiers: UInt32 {
        var result: UInt32 = 0
        if contains(.control) { result |= UInt32(controlKey) }
        if contains(.option) { result |= UInt32(optionKey) }
        if contains(.shift) { result |= UInt32(shiftKey) }
        if contains(.command) { result |= UInt32(cmdKey) }
        return result
    }
}
