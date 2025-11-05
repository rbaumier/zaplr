import Foundation

/// Filter mode for element visibility
enum FilterMode: String {
    case all = "All"
    case input = "Input"

    /// Human-readable display name
    var displayName: String {
        switch self {
        case .all:
            return "All Elements"
        case .input:
            return "Filter: Input"
        }
    }

    /// Check if element should be visible in this mode
    func shouldShow(element: UIElement) -> Bool {
        switch self {
        case .all:
            return true
        case .input:
            return element.hasAnyRole([AXRole.textField, AXRole.textArea])
        }
    }
}
