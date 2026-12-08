import Foundation
import Security

enum LicenseStatus: Equatable {
    case trialActive(daysRemaining: Int)
    case trialExpired
    case valid
    case validOffline(lastValidated: Date)
    case invalid(message: String)

    var isBlocked: Bool {
        switch self {
        case .trialExpired, .invalid: true
        case .trialActive, .valid, .validOffline: false
        }
    }

    var isLicensed: Bool {
        switch self {
        case .valid, .validOffline: true
        case .trialActive, .trialExpired, .invalid: false
        }
    }

    var displayMessage: String {
        switch self {
        case .trialActive(let days): days == 1 ? "Trial: 1 day remaining" : "Trial: \(days) days remaining"
        case .trialExpired: "Trial expired"
        case .valid: "Licensed"
        case .validOffline(let date): "Licensed (offline, last validated: \(date.formatted(date: .abbreviated, time: .omitted)))"
        case .invalid(let message): message
        }
    }
}

/// Polar license keys stored in the Keychain, and a 15-day trial dated by the Application Support folder creation.
enum License {
    static let trialDays = 15
    static let checkoutURL = URL(string: "https://buy.polar.sh/polar_cl_FGpXAKU9cWL9suVKwA4Tvl3VnpiZY76RfWegY4Ru7mW")!
    private static let validationURL = URL(string: "https://api.polar.sh/v1/customer-portal/license-keys/validate")!
    private static let organizationID = "rbaumier"
    private static let keychainQuery: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "app.zaplr.license",
        kSecAttrAccount as String: "license-key",
    ]
    private static let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Zaplr")
    /// Its modification date is the last successful online validation.
    private static let validationMarker = directory.appendingPathComponent(".do_not_remove")

    enum ActivationError: Error {
        case invalidFormat
        case rejected(String)
    }

    static var storedKey: String? {
        var result: AnyObject?
        let query = keychainQuery.merging([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func removeKey() {
        SecItemDelete(keychainQuery as CFDictionary)
    }

    private static func store(_ key: String) {
        removeKey()
        let item = keychainQuery.merging([kSecValueData as String: Data(key.utf8), kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]) { $1 }
        SecItemAdd(item as CFDictionary, nil)
    }

    /// `ZAPLR-` followed by an uppercase UUID.
    static func isWellFormed(_ key: String) -> Bool {
        key.wholeMatch(of: #/ZAPLR-[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}/#) != nil
    }

    /// `ZAPLR-1234ABCD-****-****-****-0123456789AB`
    static func masked(_ key: String) -> String {
        let parts = key.split(separator: "-", omittingEmptySubsequences: false)
        guard isWellFormed(key) else { return key }
        return ([parts[0], parts[1]] + Array(repeating: "****", count: 3) + [parts[5]]).joined(separator: "-")
    }

    static func status() async -> LicenseStatus {
        // Keys from versions before the Keychain move.
        if let legacyKey = UserDefaults.standard.string(forKey: "license_key") {
            store(legacyKey)
            UserDefaults.standard.removeObject(forKey: "license_key")
        }
        if let key = storedKey { return await validate(key) }
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: validationMarker.path, contents: nil)
        }
        // Unknown trial start: be permissive.
        guard let start = try? FileManager.default.attributesOfItem(atPath: directory.path)[.creationDate] as? Date,
              let elapsed = Calendar.current.dateComponents([.day], from: start, to: Date()).day else {
            return .trialActive(daysRemaining: trialDays)
        }
        return elapsed < trialDays ? .trialActive(daysRemaining: trialDays - elapsed) : .trialExpired
    }

    static func activate(_ rawKey: String) async -> Result<Void, ActivationError> {
        let key = rawKey.trimmingCharacters(in: .whitespaces)
        guard isWellFormed(key) else { return .failure(.invalidFormat) }
        let status = await validate(key)
        guard status.isLicensed else { return .failure(.rejected(status.displayMessage)) }
        store(key)
        return .success(())
    }

    /// Network trouble and server errors fall back to the last successful validation.
    private static func validate(_ key: String) async -> LicenseStatus {
        var request = URLRequest(url: validationURL, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["key": key, "organization_id": organizationID])

        let statusCode: Int
        do {
            statusCode = (try await URLSession.shared.data(for: request).1 as? HTTPURLResponse)?.statusCode ?? 0
        } catch {
            return offlineStatus(else: "No internet connection")
        }
        switch statusCode {
        case 200:
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? Data().write(to: validationMarker)
            return .valid
        case 401, 403: return .invalid(message: "Invalid or revoked license")
        case 429: return offlineStatus(else: "Too many validation attempts")
        case 0: return offlineStatus(else: "Unable to validate license")
        default: return offlineStatus(else: "Validation service unavailable")
        }
    }

    private static func offlineStatus(else message: String) -> LicenseStatus {
        guard let date = try? FileManager.default.attributesOfItem(atPath: validationMarker.path)[.modificationDate] as? Date else {
            return .invalid(message: message)
        }
        return .validOffline(lastValidated: date)
    }
}
