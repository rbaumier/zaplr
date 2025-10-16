import SwiftUI
import AppKit

struct SearchView: View {
    @Binding var searchQuery: String
    @Binding var results: [SearchResult]
    @Binding var selectedIndex: Int

    var onSelect: (SearchResult) -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // Results list - only show if there are matches
            // Display ABOVE the input (fzf style), anchored to bottom
            // REVERSED so Cmd+1 (first match) appears at bottom, closest to input
            if !results.isEmpty {
                let limitedResults = Array(results.prefix(30))
                // Reverse array so index 0 (best match, Cmd+1) appears at bottom
                let displayResults = limitedResults.reversed()
                let rowHeight: CGFloat = 36
                let padding: CGFloat = 8
                let maxVisibleRows: CGFloat = 10
                let actualRows = min(CGFloat(limitedResults.count), maxVisibleRows)
                let listHeight = actualRows * rowHeight + padding * 2

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(Array(displayResults.enumerated()), id: \.element.id) { displayIndex, result in
                                // Calculate original index in non-reversed array
                                // If we have 5 items [0,1,2,3,4], reversed shows [4,3,2,1,0]
                                // displayIndex 0 -> originalIndex 4
                                // displayIndex 4 -> originalIndex 0
                                let originalIndex = limitedResults.count - 1 - displayIndex
                                ResultRow(
                                    result: result,
                                    isSelected: originalIndex == selectedIndex,
                                    index: originalIndex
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
                        // Scroll to selected item (bottom position) when overlay opens
                        if !results.isEmpty && selectedIndex < results.count {
                            proxy.scrollTo(results[selectedIndex].id, anchor: .bottom)
                        }
                    }
                    .onChange(of: selectedIndex) { newIndex in
                        if !results.isEmpty && newIndex < results.count {
                            proxy.scrollTo(results[newIndex].id, anchor: .center)
                        }
                    }
                }
            }

            // Search input - FIXED at bottom
            FocusableTextField(text: $searchQuery, onSubmit: {
                if !results.isEmpty {
                    onSelect(results[selectedIndex])
                }
            })
            .frame(height: 44)
            .background(
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
            )
            .cornerRadius(8)
            .padding(12)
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
        var resultText = Text("")

        for (index, char) in title.enumerated() {
            let charText = Text(String(char))
            if matchedIndices.contains(index) {
                // Matched character - dark yellow highlight
                resultText = resultText + charText
                    .foregroundColor(Color(red: 0.9, green: 0.7, blue: 0.0))
                    .bold()
            } else {
                // Normal character
                resultText = resultText + charText
                    .foregroundColor(isSelected ? .white : .primary)
            }
        }

        return resultText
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

// Focusable TextField with NSTextField for better focus control
struct FocusableTextField: NSViewRepresentable {
    @Binding var text: String
    var onSubmit: () -> Void

    func makeNSView(context: Context) -> NSTextField {
        let textField = NSTextField()
        textField.placeholderString = "Search elements..."
        textField.isBordered = false
        textField.backgroundColor = .clear
        textField.font = .systemFont(ofSize: 18)
        textField.focusRingType = .none
        textField.delegate = context.coordinator

        // Auto-focus when created
        DispatchQueue.main.async {
            textField.window?.makeFirstResponder(textField)
        }

        return textField
    }

    func updateNSView(_ nsView: NSTextField, context: Context) {
        nsView.stringValue = text
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: FocusableTextField

        init(_ parent: FocusableTextField) {
            self.parent = parent
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let textField = obj.object as? NSTextField else { return }
            parent.text = textField.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit()
                return true
            }
            return false
        }
    }
}
