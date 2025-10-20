import Foundation

/// Parses scenario files (.scenario format) into Scenario objects
class ScenarioParser {
    enum ParseError: Error, CustomStringConvertible {
        case fileNotFound(String)
        case invalidFormat(String)
        case invalidAction(line: Int, action: String)
        case missingName
        case missingDescription

        var description: String {
            switch self {
            case .fileNotFound(let path):
                return "Scenario file not found: \(path)"
            case .invalidFormat(let message):
                return "Invalid scenario format: \(message)"
            case .invalidAction(let line, let action):
                return "Invalid action on line \(line): \(action)"
            case .missingName:
                return "Scenario must have a name (use 'name: ...')"
            case .missingDescription:
                return "Scenario must have a description (use 'description: ...')"
            }
        }
    }

    /// Parse a scenario file
    static func parse(file path: String) throws -> Scenario {
        guard FileManager.default.fileExists(atPath: path) else {
            throw ParseError.fileNotFound(path)
        }

        let contents = try String(contentsOfFile: path, encoding: .utf8)
        return try parse(contents: contents)
    }

    /// Parse scenario from string contents
    static func parse(contents: String) throws -> Scenario {
        let lines = contents.split(separator: "\n", omittingEmptySubsequences: false)

        var name: String?
        var description: String?
        var actions: [Action] = []

        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            // Skip empty lines and comments
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                continue
            }

            // Parse metadata
            if trimmed.hasPrefix("name:") {
                name = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                continue
            }

            if trimmed.hasPrefix("description:") {
                description = String(trimmed.dropFirst(12)).trimmingCharacters(in: .whitespaces)
                continue
            }

            // Parse action
            do {
                let action = try parseAction(String(trimmed))
                actions.append(action)
            } catch {
                throw ParseError.invalidAction(line: index + 1, action: String(trimmed))
            }
        }

        guard let finalName = name else {
            throw ParseError.missingName
        }

        guard let finalDescription = description else {
            throw ParseError.missingDescription
        }

        return Scenario(name: finalName, description: finalDescription, actions: actions)
    }

    /// Parse a single action line
    private static func parseAction(_ line: String) throws -> Action {
        let parts = line.split(separator: " ", maxSplits: 1).map { String($0) }
        guard let command = parts.first else {
            throw ParseError.invalidFormat("Empty action")
        }

        switch command.lowercased() {
        case "wait":
            guard parts.count == 2, let seconds = Double(parts[1]) else {
                throw ParseError.invalidFormat("wait requires seconds (e.g., 'wait 1.5')")
            }
            return .wait(seconds: seconds)

        case "hotkey":
            return .pressHotkey

        case "type":
            guard parts.count == 2 else {
                throw ParseError.invalidFormat("type requires text (e.g., 'type hello')")
            }
            return .typeQuery(text: parts[1])

        case "press":
            guard parts.count == 2 else {
                throw ParseError.invalidFormat("press requires key name (e.g., 'press Return')")
            }
            guard let key = Action.Key(rawValue: parts[1]) else {
                throw ParseError.invalidFormat("Unknown key: \(parts[1])")
            }
            return .pressKey(key: key)

        case "select":
            guard parts.count == 2 else {
                throw ParseError.invalidFormat("select requires element title (e.g., 'select Documents')")
            }
            return .selectElement(title: parts[1])

        case "verify_overlay_shown":
            if parts.count == 2, let count = Int(parts[1]) {
                return .verifyOverlayShown(expectedCount: count)
            }
            return .verifyOverlayShown(expectedCount: nil)

        case "verify_overlay_hidden":
            return .verifyOverlayHidden

        case "verify_element_count":
            guard parts.count == 2, let count = Int(parts[1]) else {
                throw ParseError.invalidFormat("verify_element_count requires count (e.g., 'verify_element_count 10')")
            }
            return .verifyElementCount(count: count)

        case "verify_results":
            guard parts.count == 2, let count = Int(parts[1]) else {
                throw ParseError.invalidFormat("verify_results requires count (e.g., 'verify_results 5')")
            }
            return .verifySearchResults(count: count)

        default:
            throw ParseError.invalidFormat("Unknown command: \(command)")
        }
    }
}
