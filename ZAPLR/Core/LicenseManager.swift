import Foundation

enum LicenseStatus {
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
            return "Trial: \(days) days remaining"
        case .trialExpired:
            return "Trial expired"
        case .valid:
            return "Licensed"
        case .validOffline(let date):
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            return "Licensed (offline, last validated: \(formatter.string(from: date)))"
        case .invalid(let message):
            return message
        }
    }
}
