import SwiftUI
import AppKit

struct FilterModeTag: View {
    let filterMode: FilterMode

    var body: some View {
        if filterMode != .all {
            Text("input")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white)
                .padding(.leading, 10)
                .padding(.trailing, 6)
                .padding(.vertical, 6)
                .background(
                    ZStack {
                        VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                        Color(red: 10/255, green: 17/255, blue: 32/255)
                            .opacity(0.6)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                )
                .fixedSize()
        }
    }
}

struct SearchView: View {
    @Binding var searchQuery: String
    @Binding var results: [SearchResult]
    @Binding var selectedIndex: Int
    @Binding var filterMode: FilterMode

    var onSelect: (SearchResult) -> Void
    var onSelectWithModifiers: ((SearchResult, NSEvent.ModifierFlags) -> Void)?
    var onCancel: () -> Void
    var onNumberKey: ((Int) -> Void)?
    var onPassthroughShortcut: (() -> Void)?
    var onPreferencesRequested: (() -> Void)?
    var onBackspaceOnEmpty: (() -> Void)?
    var onSearchTextChange: (() -> Void)?

    // Focus management
    private enum Field: Hashable {
        case searchInput
    }
    @FocusState private var focusedField: Field?

    var body: some View {
        VStack(spacing: 0) {
            // Search input - at TOP now (normal order)
            HStack(spacing: 0) {
                FilterModeTag(filterMode: filterMode)
                    .padding(.leading, 8)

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
                    },
                    onBackspaceOnEmpty: {
                        onBackspaceOnEmpty?()
                    },
                    onSearchTextChange: {
                        onSearchTextChange?()
                    }
                )
                .frame(width: filterMode == .all ? 258 : 200)
                .focused($focusedField, equals: .searchInput)
            }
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
    var onBackspaceOnEmpty: (() -> Void)?
    var onSearchTextChange: (() -> Void)?

    func makeNSView(context: Context) -> InsetTextField {
        let textField = InsetTextField()
        textField.placeholderString = "Search elements..."
        textField.isBordered = false
        textField.backgroundColor = .clear

        // Use systemFont directly (it's not autoreleased)
        textField.font = NSFont.systemFont(ofSize: 18)

        textField.focusRingType = .none
        textField.delegate = context.coordinator
        textField.textInset = 7  // Set the inset amount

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

            // Install local event monitor to intercept ONLY specific events
            // DEFAULT: Let NSTextField handle everything normally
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

                let modifiers = event.modifierFlags
                let deviceIndependentFlags = modifiers.intersection([.command, .option, .shift, .control])

                // ===== INTERCEPT Return key (with/without modifiers) =====
                if event.keyCode == 36 {
                    debugLog("🔑 Return key detected")
                    let returnFlags = event.modifierFlags.intersection([.command, .option, .shift, .control])

                    if returnFlags.contains(.command) || returnFlags.contains(.option) {
                        debugLog("   → Calling onSubmitWithModifiers")
                        if TestingEnvironment.shared.isTestMode {
                            if returnFlags.contains(.command) {
                                ActionLogger.shared.log("key_pressed", context: ["key": "cmd+return"])
                            } else if returnFlags.contains(.option) {
                                ActionLogger.shared.log("key_pressed", context: ["key": "alt+return"])
                            }
                        }
                        self.parent.onSubmitWithModifiers?(event.modifierFlags)
                        return nil // Consume
                    }

                    debugLog("   → Calling normal onSubmit")
                    self.parent.onSubmit()
                    return nil // Consume
                }

                // ===== INTERCEPT Cmd+1-9 for element selection =====
                if deviceIndependentFlags.contains(.command) {
                    let numberKeyCodes: [UInt16: Int] = [18: 1, 19: 2, 20: 3, 21: 4, 23: 5]
                    if let number = numberKeyCodes[event.keyCode] {
                        debugLog("🔑 CMD+\(number) detected")
                        self.parent.onNumberKey?(number)
                        return nil // Consume
                    }

                    // ===== INTERCEPT Cmd+Backspace to clear text =====
                    if event.keyCode == 51 {
                        debugLog("🔑 CMD+Backspace detected - clearing search text")
                        self.parent.text = ""
                        if let textField = self.textField {
                            textField.stringValue = ""
                        }
                        if TestingEnvironment.shared.isTestMode {
                            ActionLogger.shared.log("key_pressed", context: ["key": "cmd+backspace"])
                            ActionLogger.shared.log("search_text_cleared")
                        }
                        return nil // Consume
                    }
                }

                // ===== INTERCEPT Backspace on empty text =====
                if event.keyCode == 51 && deviceIndependentFlags.isEmpty {
                    if self.parent.text.isEmpty {
                        debugLog("🔑 Backspace on empty text - calling onBackspaceOnEmpty")
                        self.parent.onBackspaceOnEmpty?()
                        return nil // Consume
                    }
                }

                // ===== Arrow keys handling =====
                let arrowKeyCodes: Set<UInt16> = [123, 124, 125, 126]  // left, right, down, up
                if arrowKeyCodes.contains(event.keyCode) {
                    // Let ALL arrow keys through - doCommandBy will block bare arrows for spatial nav
                    // and allow modified arrows (Opt/Ctrl/Cmd) for text navigation
                    return event
                }

                // ===== BLOCK other Option/Control shortcuts (don't pass anywhere) =====
                if deviceIndependentFlags.contains(.option) || deviceIndependentFlags.contains(.control) {
                    debugLog("🔑 Option/Control shortcut: keyCode \(event.keyCode) - blocking")
                    return nil // Consume
                }

                // ===== DEFAULT: Let NSTextField handle everything else =====
                // This includes Cmd+A, Cmd+C, Cmd+V, Cmd+X, Cmd+Z, etc.
                return event
            }

            debugLog("✅ Event monitor installed for text field")
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let textField = obj.object as? NSTextField else { return }
            parent.text = textField.stringValue
            parent.onSearchTextChange?()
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

            // Block arrow keys without modifiers - they're used for spatial navigation
            if commandSelector == #selector(NSResponder.moveUp(_:)) ||
               commandSelector == #selector(NSResponder.moveDown(_:)) ||
               commandSelector == #selector(NSResponder.moveLeft(_:)) ||
               commandSelector == #selector(NSResponder.moveRight(_:)) {
                debugLog("🔑 Arrow key blocked in doCommandBy - used for spatial navigation")
                return true // Block - let global event monitor handle it
            }

            return false
        }
    }
}
