import SwiftUI
import AppKit

struct SearchView: View {
    @Binding var searchQuery: String
    @Binding var results: [SearchResult]
    @Binding var selectedIndex: Int

    var onSelect: (SearchResult) -> Void
    var onSelectWithModifiers: ((SearchResult, NSEvent.ModifierFlags) -> Void)?
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Search input - at TOP now (normal order)
            FocusableTextField(
                text: $searchQuery,
                onSubmit: {
                    if !results.isEmpty {
                        onSelect(results[selectedIndex])
                    }
                },
                onSubmitWithModifiers: { modifiers in
                    if !results.isEmpty {
                        onSelectWithModifiers?(results[selectedIndex], modifiers)
                    }
                }
            )
            .frame(height: 44)
            .background(
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
            )
            .cornerRadius(8)
            .padding(.horizontal, 20)  // Increased from 12 to 20
            .padding(.vertical, 12)

            // Results list - BELOW search input (normal order)
            if !results.isEmpty {
                let limitedResults = Array(results.prefix(30))
                // Normal order - index 0 (best match) at top
                let rowHeight: CGFloat = 36
                let padding: CGFloat = 8
                let maxVisibleRows: CGFloat = 10
                let actualRows = min(CGFloat(limitedResults.count), maxVisibleRows)
                let listHeight = actualRows * rowHeight + padding * 2

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(Array(limitedResults.enumerated()), id: \.element.id) { index, result in
                                ResultRow(
                                    result: result,
                                    isSelected: index == selectedIndex,
                                    index: index
                                )
                                .frame(height: rowHeight)
                                .onTapGesture {
                                    onSelect(result)
                                }
                                .id(result.id)
                            }
                        }
                        .padding(padding)
                    }
                    .frame(height: listHeight)
                    .background(
                        VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                    )
                    .cornerRadius(8)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .onAppear {
                        // Scroll to selected item when overlay opens
                        if !results.isEmpty && selectedIndex < results.count {
                            proxy.scrollTo(results[selectedIndex].id, anchor: .top)
                        }
                    }
                    .onChange(of: selectedIndex) { newIndex in
                        if !results.isEmpty && newIndex < results.count {
                            proxy.scrollTo(results[newIndex].id, anchor: .center)
                        }
                    }
                }
            }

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

        // Auto-focus when created
        DispatchQueue.main.async {
            textField.window?.makeFirstResponder(textField)
        }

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

                debugLog("🎹 Event monitor - keyCode: \(event.keyCode), modifiers: \(event.modifierFlags)")

                // Return key = keyCode 36
                if event.keyCode == 36 {
                    let modifiers = event.modifierFlags

                    debugLog("🔑 Return key detected in event monitor with modifiers: \(modifiers) (raw: \(modifiers.rawValue))")

                    // Filter device-independent flags
                    let deviceIndependentFlags = modifiers.intersection([.command, .option, .shift, .control])

                    debugLog("   Device-independent flags: \(deviceIndependentFlags) (raw: \(deviceIndependentFlags.rawValue))")

                    // If Cmd or Alt is pressed, call modifier callback
                    if deviceIndependentFlags.contains(.command) || deviceIndependentFlags.contains(.option) {
                        debugLog("   → Calling onSubmitWithModifiers from event monitor")
                        self.parent.onSubmitWithModifiers?(modifiers)
                        return nil // Consume the event
                    }

                    // Normal Return - call normal submit
                    debugLog("   → Calling normal onSubmit from event monitor")
                    self.parent.onSubmit()
                    return nil // Consume the event
                }

                // Let other keys pass through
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
