import Foundation

/// Represents a test scenario composed of multiple actions
struct Scenario {
    let name: String
    let description: String
    let actions: [Action]

    init(name: String, description: String, actions: [Action]) {
        self.name = name
        self.description = description
        self.actions = actions
    }
}

/// Represents a single action in a test scenario
enum Action {
    case wait(seconds: Double)
    case pressHotkey
    case typeQuery(text: String)
    case pressKey(key: Key)
    case selectElement(title: String)
    case verifyOverlayShown(expectedCount: Int?)
    case verifyOverlayHidden
    case verifyElementCount(count: Int)
    case verifySearchResults(count: Int)

    enum Key: String {
        case enter = "Return"
        case escape = "Escape"
        case arrowUp = "Up"
        case arrowDown = "Down"
        case arrowLeft = "Left"
        case arrowRight = "Right"
        case cmdR = "Cmd+R"
    }
}

extension Action {
    /// Convert action to a human-readable description
    var description: String {
        switch self {
        case .wait(let seconds):
            return "Wait \(seconds) seconds"
        case .pressHotkey:
            return "Press hotkey (Cmd+Alt+Ctrl+Shift+F)"
        case .typeQuery(let text):
            return "Type query: '\(text)'"
        case .pressKey(let key):
            return "Press \(key.rawValue)"
        case .selectElement(let title):
            return "Select element: '\(title)'"
        case .verifyOverlayShown(let count):
            if let count = count {
                return "Verify overlay shown with \(count) elements"
            }
            return "Verify overlay shown"
        case .verifyOverlayHidden:
            return "Verify overlay hidden"
        case .verifyElementCount(let count):
            return "Verify \(count) elements extracted"
        case .verifySearchResults(let count):
            return "Verify \(count) search results"
        }
    }
}
