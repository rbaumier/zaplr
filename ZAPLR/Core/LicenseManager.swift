import Foundation

enum LicenseStatus {
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter
    }()

    case trialActive(daysRemaining: Int)
    case trialExpired
    case valid
    case validOffline(lastValidated: Date)
    case invalid(message: String)

    var isBlocked: Bool {
        switch self {
        case .trialExpired, .invalid:
            return true
        default:
            return false
        }
    }

    var displayMessage: String {
        switch self {
        case .trialActive(let days):
            return days == 1 ? "Trial: 1 day remaining" : "Trial: \(days) days remaining"
        case .trialExpired:
            return "Trial expired"
        case .valid:
            return "Licensed"
        case .validOffline(let date):
            return "Licensed (offline, last validated: \(Self.dateFormatter.string(from: date)))"
        case .invalid(let message):
            return message
        }
    }
}
