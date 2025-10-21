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

class LicenseManager {
    static let shared = LicenseManager()
    private init() {}

    private var appSupportDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    private var zaplrDir: URL {
        appSupportDir.appendingPathComponent("ZAPLR")
    }

    private var validationFile: URL {
        zaplrDir.appendingPathComponent(".do_not_remove")
    }

    private func ensureAppSupportDirectoryExists() {
        if !FileManager.default.fileExists(atPath: zaplrDir.path) {
            try? FileManager.default.createDirectory(at: zaplrDir, withIntermediateDirectories: true)
            // Create marker file on first run
            try? "".write(to: validationFile, atomically: true, encoding: .utf8)
        }
    }

    private func getTrialStartDate() -> Date? {
        ensureAppSupportDirectoryExists()

        guard let attrs = try? FileManager.default.attributesOfItem(atPath: zaplrDir.path),
              let creationDate = attrs[.creationDate] as? Date else {
            return nil
        }

        return creationDate
    }

    private func getDaysSinceTrialStart() -> Int? {
        guard let startDate = getTrialStartDate() else {
            return nil
        }

        let days = Calendar.current.dateComponents([.day], from: startDate, to: Date()).day
        return days
    }
}
