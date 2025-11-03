import SwiftUI
import AppKit

struct SearchView: View {
    @Binding var searchQuery: String
    @Binding var results: [SearchResult]
    @Binding var selectedIndex: Int

    var onSelect: (SearchResult) -> Void
    var onSelectWithModifiers: ((SearchResult, NSEvent.ModifierFlags) -> Void)?
    var onCancel: () -> Void
    var onNumberKey: ((Int) -> Void)?
    var onPassthroughShortcut: (() -> Void)?
    var onPreferencesRequested: (() -> Void)?

    // Focus management
    private enum Field: Hashable {
        case searchInput
    }
    @FocusState private var focusedField: Field?

    var body: some View {
        VStack(spacing: 0) {
            // Search input - at TOP now (normal order)
            FocusableTextField(
                text: $searchQuery,
                onSubmit: {
                    if TestingEnvironment.shared.isTestMode {
                        ActionLogger.shared.log("key_pressed", context: ["key": "return"])
                    }
                    if !results.isEmpty {
                        onSelect(results[selectedIndex])
                    }
                },
                onSubmitWithModifiers: { modifiers in
                    if !results.isEmpty {
                        onSelectWithModifiers?(results[selectedIndex], modifiers)
                    }
                },
                onNumberKey: { number in
                    onNumberKey?(number)
                },
                onPassthroughShortcut: {
                    onPassthroughShortcut?()
                },
                onPreferencesRequested: {
                    onPreferencesRequested?()
                }
            )
            .focused($focusedField, equals: .searchInput)
            .frame(height: 44)
            .background(
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
            )
            .cornerRadius(8)
            .padding(.horizontal, 20)  // Increased from 12 to 20
            .padding(.vertical, 12)
            .onAppear {
                // Focus the search field when view appears
                focusedField = .searchInput
            }

            // Results list - HIDDEN (we only use visual labels on screen)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ResultRow: View {
    let result: SearchResult
    let isSelected: Bool
    let index: Int

    var body: some View {
        HStack {
            Image(systemName: iconForRole(result.element.role))
                .frame(width: 20)
                .foregroundColor(isSelected ? .white : .gray)

            // Highlight matched characters
            highlightedText()
                .font(.system(size: 14))
                .lineLimit(1)

            Spacer()

            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(.gray)
            } else if index < 35 {
                let letters = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
                let letterIndex = index - 9
                if letterIndex < letters.count {
                    Text("⌘\(letters[letterIndex])")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor : Color.clear)
        .cornerRadius(6)
    }

    private func highlightedText() -> Text {
        let title = result.element.title
        let matchedIndices = Set(result.matchedIndices)

        // BUGFIX: Use AttributedString instead of Text concatenation to avoid stack overflow
        // Concatenating Text with + for each character causes infinite recursion on long strings
        var attributedString = AttributedString(title)

        for (index, _) in title.enumerated() {
            let startIndex = attributedString.index(attributedString.startIndex, offsetByCharacters: index)
            let endIndex = attributedString.index(startIndex, offsetByCharacters: 1)

            if matchedIndices.contains(index) {
                // Matched character - dark yellow highlight
                attributedString[startIndex..<endIndex].foregroundColor = Color(red: 0.9, green: 0.7, blue: 0.0)
                attributedString[startIndex..<endIndex].font = .system(size: 14).bold()
            } else {
                // Normal character
                attributedString[startIndex..<endIndex].foregroundColor = isSelected ? .white : .primary
            }
        }

        return Text(attributedString)
    }

    private func iconForRole(_ role: String) -> String {
        switch role {
        case "AXButton": return "rectangle.fill"
        case "AXLink": return "link"
        case "AXMenuItem": return "list.bullet"
        case "AXTextField": return "text.cursor"
        case "AXCheckBox": return "checkmark.square"
        default: return "circle.fill"
        }
    }
}

struct SearchResult: Identifiable {
    let id = UUID()
    let element: UIElement
    let score: Int
    let matchedIndices: [Int]
}

// Visual effect blur for backdrop
struct VisualEffectBlur: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// Custom NSTextFieldCell with horizontal text inset/padding
class InsetTextFieldCell: NSTextFieldCell {
    var textInset: CGFloat = 12

    override func drawingRect(forBounds rect: NSRect) -> NSRect {
        return rect.insetBy(dx: textInset, dy: 0)
    }

    override func titleRect(forBounds rect: NSRect) -> NSRect {
        return rect.insetBy(dx: textInset, dy: 0)
    }

    override func select(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?, start selStart: Int, length selLength: Int) {
        let insetRect = rect.insetBy(dx: textInset, dy: 0)
        super.select(withFrame: insetRect, in: controlView, editor: textObj, delegate: delegate, start: selStart, length: selLength)
    }

    override func edit(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?, event: NSEvent?) {
        let insetRect = rect.insetBy(dx: textInset, dy: 0)
        super.edit(withFrame: insetRect, in: controlView, editor: textObj, delegate: delegate, event: event)
    }
}

// Custom NSTextField that uses InsetTextFieldCell
class InsetTextField: NSTextField {
    var textInset: CGFloat = 12 {
        didSet {
            if let cell = self.cell as? InsetTextFieldCell {
                cell.textInset = textInset
            }
        }
    }

    override class var cellClass: AnyClass? {
        get { return InsetTextFieldCell.self }
        set {}
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        if let cell = self.cell as? InsetTextFieldCell {
            cell.textInset = textInset
        }
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        if let cell = self.cell as? InsetTextFieldCell {
            cell.textInset = textInset
        }
    }
}

// Focusable TextField with NSTextField for better focus control
struct FocusableTextField: NSViewRepresentable {
    @Binding var text: String
    var onSubmit: () -> Void
    var onSubmitWithModifiers: ((NSEvent.ModifierFlags) -> Void)?
    var onNumberKey: ((Int) -> Void)?
    var onPassthroughShortcut: (() -> Void)?
    var onPreferencesRequested: (() -> Void)?

    func makeNSView(context: Context) -> InsetTextField {
        let textField = InsetTextField()
        textField.placeholderString = "Search elements..."
        textField.isBordered = false
        textField.backgroundColor = .clear

        // Use systemFont directly (it's not autoreleased)
        textField.font = NSFont.systemFont(ofSize: 18)

        textField.focusRingType = .none
        textField.delegate = context.coordinator
        textField.textInset = 12  // Set the inset amount

        // Install local event monitor for Return key with modifiers
        // This captures events BEFORE SwiftUI processes them
        context.coordinator.installEventMonitor(for: textField)

        // Focus is now handled by @FocusState in SearchView
        return textField
    }

    func updateNSView(_ nsView: InsetTextField, context: Context) {
        nsView.stringValue = text
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: FocusableTextField
        var eventMonitor: Any?
        weak var textField: InsetTextField?

        init(_ parent: FocusableTextField) {
            self.parent = parent
        }

        deinit {
            if let monitor = eventMonitor {
                NSEvent.removeMonitor(monitor)
            }
        }

        func installEventMonitor(for textField: InsetTextField) {
            self.textField = textField

            // Install local event monitor to intercept Return key events
            // This runs BEFORE the event reaches the text field
            eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self = self else { return event }

                // Only process if our text field is the first responder
                guard self.textField?.window?.firstResponder == self.textField?.currentEditor() else {
                    return event
                }

                // Use centralized decision logic: only intercept if overlay visible and preferences closed
                guard KeyboardEventManager.shared.shouldInterceptShortcuts(context: "SearchView") else {
                    return event
                }

                // Arrow keys: left=123, right=124, up=126, down=125
                let arrowKeyCodes: Set<UInt16> = [123, 124, 125, 126]

                // Check modifier keys
                let modifiers = event.modifierFlags
                let deviceIndependentFlags = modifiers.intersection([.command, .option, .shift, .control])

                // Allow arrow keys with any modifiers (for text navigation)
                if arrowKeyCodes.contains(event.keyCode) {
                    debugLog("🔑 Arrow key detected: keyCode \(event.keyCode) - allowing for text navigation")
                    return event
                }

                // Option or Control shortcuts: re-post to app and hide Zaplr
                if deviceIndependentFlags.contains(.option) || deviceIndependentFlags.contains(.control) {
                    debugLog("🔑 Option/Control shortcut detected: keyCode \(event.keyCode) - re-posting and hiding")

                    // Hide Zaplr first
                    self.parent.onPassthroughShortcut?()

                    // Re-post the event to the system so it reaches the underlying app
                    if let cgEvent = event.cgEvent {
                        cgEvent.post(tap: .cghidEventTap)
                        debugLog("   → Event re-posted to system")
                    }

                    return nil // Consume original event
                }

                // Return key = keyCode 36
                // IMPORTANT: Handle Return BEFORE checking .command flag
                // so that Cmd+Enter can be processed correctly
                if event.keyCode == 36 {
                    debugLog("🔑 Return key detected")

                    // Check for modifiers on Return
                    let returnModifiers = event.modifierFlags
                    let returnFlags = returnModifiers.intersection([.command, .option, .shift, .control])

                    // If Cmd or Alt is pressed with Return, call modifier callback
                    if returnFlags.contains(.command) || returnFlags.contains(.option) {
                        debugLog("   → Calling onSubmitWithModifiers")
                        if TestingEnvironment.shared.isTestMode {
                            if returnFlags.contains(.command) {
                                ActionLogger.shared.log("key_pressed", context: ["key": "cmd+return"])
                            } else if returnFlags.contains(.option) {
                                ActionLogger.shared.log("key_pressed", context: ["key": "alt+return"])
                            }
                        }
                        self.parent.onSubmitWithModifiers?(returnModifiers)
                        return nil // Consume the event
                    }

                    // Normal Return - call normal submit
                    debugLog("   → Calling normal onSubmit")
                    self.parent.onSubmit()
                    return nil // Consume the event
                }

                // CMD shortcuts handling
                if deviceIndependentFlags.contains(.command) {
                    // CMD+1 to CMD+5 for direct element selection
                    // keyCodes: 1=18, 2=19, 3=20, 4=21, 5=23
                    let numberKeyCodes: [UInt16: Int] = [18: 1, 19: 2, 20: 3, 21: 4, 23: 5]
                    if let number = numberKeyCodes[event.keyCode] {
                        debugLog("🔑 CMD+\(number) detected")
                        self.parent.onNumberKey?(number)
                        return nil // Consume the event
                    }

                    // CMD+A to CMD+Z (letters): re-post to app and hide Zaplr
                    // Letter keyCodes: A=0, B=11, C=8, D=2, E=14, F=3, G=5, H=4, I=34, J=38, K=40, L=37, M=46,
                    //                  N=45, O=31, P=35, Q=12, R=15, S=1, T=17, U=32, V=9, W=13, X=7, Y=16, Z=6
                    let letterKeyCodes: Set<UInt16> = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15, 16, 17, 31, 32, 34, 35, 37, 38, 40, 45, 46]
                    if letterKeyCodes.contains(event.keyCode) {
                        debugLog("🔑 CMD+letter detected: keyCode \(event.keyCode) - re-posting and hiding")

                        // Hide Zaplr first
                        self.parent.onPassthroughShortcut?()

                        // Re-post the event to the system so it reaches the underlying app
                        if let cgEvent = event.cgEvent {
                            cgEvent.post(tap: .cghidEventTap)
                            debugLog("   → Event re-posted to system")
                        }

                        return nil // Consume original event
                    }

                    // Block all other CMD shortcuts
                    debugLog("🔑 Blocking CMD shortcut: keyCode \(event.keyCode)")
                    return nil // Consume the event
                }

                // Let all other keys pass through (including Cmd+A, Cmd+C, Cmd+V, etc.)
                return event
            }

            debugLog("✅ Event monitor installed for text field")
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let textField = obj.object as? NSTextField else { return }
            parent.text = textField.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            // Note: Return key events are now handled by the event monitor
            // This fallback is kept for safety, but should rarely be called

            // Prevent line breaks in the text field
            if commandSelector == #selector(NSResponder.insertNewline(_:)) ||
               commandSelector == #selector(NSResponder.insertLineBreak(_:)) ||
               commandSelector == #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)) {
                debugLog("⚠️ doCommandBy called for Return (fallback) - event monitor should have handled this")
                parent.onSubmit()
                return true
            }

            return false
        }
    }
}
