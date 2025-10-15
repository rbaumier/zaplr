import SwiftUI

struct SearchView: View {
    @Binding var searchQuery: String
    @Binding var results: [SearchResult]
    @Binding var selectedIndex: Int

    @FocusState private var isTextFieldFocused: Bool

    var onSelect: (SearchResult) -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Search input
            TextField("Search elements...", text: $searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 18))
                .padding(12)
                .background(Color.black.opacity(0.3))
                .cornerRadius(8)
                .padding(12)
                .focused($isTextFieldFocused)
                .onSubmit {
                    if !results.isEmpty {
                        onSelect(results[selectedIndex])
                    }
                }

            // Results list with loading state
            if results.isEmpty && !searchQuery.isEmpty {
                Text("No matches found")
                    .foregroundColor(.gray)
                    .frame(maxHeight: .infinity)
            } else if results.isEmpty {
                Text("Type to search UI elements...")
                    .foregroundColor(.gray)
                    .frame(maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(Array(results.prefix(10).enumerated()), id: \.element.id) { index, result in
                                ResultRow(
                                    result: result,
                                    isSelected: index == selectedIndex,
                                    index: index
                                )
                                .onTapGesture {
                                    onSelect(result)
                                }
                                .id(result.id)
                            }
                        }
                        .padding(8)
                    }
                    .frame(height: 400)
                    .onChange(of: selectedIndex) { newIndex in
                        if !results.isEmpty && newIndex < results.count {
                            proxy.scrollTo(results[newIndex].id, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(width: 600)
        .background(
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
        )
        .cornerRadius(16)
        .shadow(radius: 20)
        .onAppear {
            isTextFieldFocused = true
        }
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

            Text(result.element.title)
                .font(.system(size: 14))
                .foregroundColor(isSelected ? .white : .primary)
                .lineLimit(1)

            Spacer()

            if index < 10 {
                Text("⌘\(index == 9 ? 0 : index + 1)")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor : Color.clear)
        .cornerRadius(6)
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
