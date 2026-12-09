import AppKit
import SwiftUI

struct OverlayContentView: View {
    let controller: OverlayController
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        if let error = controller.error {
            ErrorView(error: error, onRetry: controller.rescan)
        } else {
            HStack(spacing: 0) {
                if controller.filterMode == .input {
                    Text("input")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.leading, 10)
                        .padding(.trailing, 6)
                        .padding(.vertical, 6)
                        .background {
                            ZStack {
                                HUDBackground()
                                Color(red: 10 / 255, green: 17 / 255, blue: 32 / 255).opacity(0.6)
                            }
                            .clipShape(.rect(cornerRadius: 4))
                        }
                        .fixedSize()
                        .accessibilityLabel("Filter: Inputs")
                        .padding(.leading, 8)
                }
                SearchField(text: Binding(get: { controller.searchQuery }, set: controller.search),
                            placeholder: controller.scan == nil ? "Search elements..." : "Scanning…")
                    // Typed text hides the placeholder: the scan stays visible, without resizing the panel.
                    .overlay(alignment: .trailing) {
                        if controller.scan != nil {
                            ProgressView()
                                .controlSize(.small)
                                .accessibilityLabel("Scanning")
                        }
                    }
                    .padding(.horizontal, 7)
                    .frame(width: controller.filterMode == .all ? 258 : 200)
                    .focused($isSearchFocused)
                    .accessibilityLabel("Search field")
            }
            .frame(height: 44)
            .background(HUDBackground())
            .clipShape(.rect(cornerRadius: 8))
            .onAppear { isSearchFocused = true }
        }
    }
}

private struct ErrorView: View {
    let error: AccessibilityError
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: error == .permissionDenied ? "lock.shield" : "app.dashed")
                .font(.system(size: 48))
                .foregroundStyle(.red)
            Text(error.title)
                .font(.headline)
            Text(error.message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            HStack(spacing: 12) {
                if error == .permissionDenied {
                    Button("Open System Settings") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                    }
                    .buttonStyle(.borderedProminent)
                }
                // Without a target app a retry fails the same way.
                if error != .noFocusedApp {
                    Button("Retry", action: onRetry)
                        .buttonStyle(.bordered)
                }
            }
        }
        .frame(width: 400, height: 300)
        .background(HUDBackground())
        .clipShape(.rect(cornerRadius: 16))
    }
}

private struct HUDBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// AppKit text field: Return, arrows and ⌘digits are handled by `OverlayController`'s key monitor;
/// bare arrows must not move the caret.
private struct SearchField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.backgroundColor = .clear
        field.font = .systemFont(ofSize: 18)
        field.focusRingType = .none
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
        field.placeholderString = placeholder
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SearchField

        init(parent: SearchField) { self.parent = parent }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            parent.text = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            let blocked: Set<Selector> = [
                #selector(NSResponder.moveUp(_:)), #selector(NSResponder.moveDown(_:)),
                #selector(NSResponder.moveLeft(_:)), #selector(NSResponder.moveRight(_:)),
                #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertLineBreak(_:)),
                #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)),
            ]
            return blocked.contains(selector)
        }
    }
}
