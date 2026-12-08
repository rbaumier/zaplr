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
    /// How long a key stays licensed without reaching Polar, counted from the last successful online validation.
    static let offlineGraceDays = 30
    private static let validationURL = URL(string: "https://api.polar.sh/v1/customer-portal/license-keys/validate")!
    /// Production Polar organization "rbaumier" (`GET /v1/customer-portal/organizations/rbaumier`). Polar answers 422 to anything else.
    private static let organizationID = "0a537070-a393-4294-9d30-fb3479359548"
    private static let keychainQuery: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "app.zaplr.license",
        kSecAttrAccount as String: "license-key",
    ]
    private static let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Zaplr")
    /// Exists only after a successful online validation of the stored key; its modification date is the last one.
    private static let validationMarker = directory.appendingPathComponent(".do_not_remove")
    private static let rejectedMessage = "Invalid, expired or revoked license"

    enum ActivationError: Error {
        case invalidFormat
        case rejected(String)
    }

    /// What Polar's answer means for a key.
    enum Verdict: Equatable {
        case granted
        case rejected
        /// No usable answer (offline, rate-limited, server error); the message says which.
        case unreachable(String)
    }

    static var storedKey: String? {
        var result: AnyObject?
        let query = keychainQuery.merging([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func removeKey() {
        SecItemDelete(keychainQuery as CFDictionary)
        try? FileManager.default.removeItem(at: validationMarker)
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
        _ = legacyKeyMigration
        if let key = storedKey { return await validate(key) }
        // The folder's creation date is the trial start.
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Unknown trial start: be permissive.
        guard let start = try? FileManager.default.attributesOfItem(atPath: directory.path)[.creationDate] as? Date,
              let elapsed = Calendar.current.dateComponents([.day], from: start, to: Date()).day else {
            return .trialActive(daysRemaining: trialDays)
        }
        return elapsed < trialDays ? .trialActive(daysRemaining: trialDays - elapsed) : .trialExpired
    }

    /// Stores the key only once Polar grants it online.
    static func activate(_ rawKey: String) async -> Result<Void, ActivationError> {
        let key = rawKey.trimmingCharacters(in: .whitespaces)
        guard isWellFormed(key) else { return .failure(.invalidFormat) }
        switch await verdict(for: key) {
        case .rejected: return .failure(.rejected(rejectedMessage))
        case .unreachable(let reason): return .failure(.rejected("\(reason). Connect to the internet to activate your license."))
        case .granted:
            let keychainStatus = store(key)
            guard keychainStatus == errSecSuccess else {
                debugLog("License: Keychain write failed (OSStatus \(keychainStatus))")
                return .failure(.rejected("Your license is valid, but Zaplr couldn't save it to the Keychain (error \(keychainStatus)). Please try again."))
            }
            markValidated()
            return .success(())
        }
    }

    /// Maps an answer of Polar's `/license-keys/validate`; `statusCode` is nil when no response arrived.
    static func verdict(statusCode: Int?, body: Data, now: Date) -> Verdict {
        switch statusCode {
        case nil: return .unreachable("No internet connection")
        case 200:
            guard let key = try? decoder.decode(ValidatedKey.self, from: body), key.status == "granted" else { return .rejected }
            if let expiry = key.expiresAt, expiry <= now { return .rejected }
            return .granted
        // Polar's documented "this key is not valid" answers; anything else (429, 5xx, a proxy or captive portal) is not a verdict.
        case 400, 404, 422: return .rejected
        case let code?: return .unreachable("Unexpected response from the license server (\(code))")
        }
    }

    /// Licensed offline only within the grace period after the last online validation.
    static func offlineStatus(lastValidated: Date?, now: Date, reason: String) -> LicenseStatus {
        guard let lastValidated, now.timeIntervalSince(lastValidated) < Double(offlineGraceDays) * 86_400 else {
            return .invalid(message: "\(reason). Connect to the internet to verify your license.")
        }
        return .validOffline(lastValidated: lastValidated)
    }

    // MARK: - Private

    /// Polar's `ValidatedLicenseKey`, reduced to what decides validity.
    private struct ValidatedKey: Decodable {
        let status: String
        let expiresAt: Date?

        enum CodingKeys: String, CodingKey {
            case status
            case expiresAt = "expires_at"
        }
    }

    /// Polar dates are ISO 8601 with fractional seconds, which `.iso8601` rejects.
    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            try Date(decoder.singleValueContainer().decode(String.self), strategy: .iso8601)
        }
        return decoder
    }()

    /// Moves a key stored by versions before the Keychain move; runs once per launch.
    private static let legacyKeyMigration: Void = {
        guard let legacyKey = UserDefaults.standard.string(forKey: "license_key") else { return }
        let keychainStatus = store(legacyKey)
        // Keep the legacy copy until the Keychain holds it: the next launch retries.
        guard keychainStatus == errSecSuccess else {
            debugLog("License: legacy key migration failed (OSStatus \(keychainStatus))")
            return
        }
        UserDefaults.standard.removeObject(forKey: "license_key")
    }()

    /// Updates in place, so a failed write never loses the previous key.
    private static func store(_ key: String) -> OSStatus {
        let attributes: [String: Any] = [
            kSecValueData as String: Data(key.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]
        let updateStatus = SecItemUpdate(keychainQuery as CFDictionary, attributes as CFDictionary)
        guard updateStatus == errSecItemNotFound else { return updateStatus }
        return SecItemAdd(keychainQuery.merging(attributes) { $1 } as CFDictionary, nil)
    }

    private static func markValidated() {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? Data().write(to: validationMarker)
    }

    private static func validate(_ key: String) async -> LicenseStatus {
        switch await verdict(for: key) {
        case .granted:
            markValidated()
            return .valid
        case .rejected:
            try? FileManager.default.removeItem(at: validationMarker)
            return .invalid(message: rejectedMessage)
        case .unreachable(let reason):
            let lastValidated = try? FileManager.default.attributesOfItem(atPath: validationMarker.path)[.modificationDate] as? Date
            return offlineStatus(lastValidated: lastValidated, now: Date(), reason: reason)
        }
    }

    private static func verdict(for key: String) async -> Verdict {
        var request = URLRequest(url: validationURL, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["key": key, "organization_id": organizationID])
        let body: Data
        let response: URLResponse
        do {
            (body, response) = try await URLSession.shared.data(for: request)
        } catch {
            return verdict(statusCode: nil, body: Data(), now: Date())
        }
        let statusCode = (response as? HTTPURLResponse)?.statusCode
        // 422 means Zaplr sends a malformed request (e.g. a wrong organization ID), so every key gets refused.
        if statusCode == 422 { debugLog("License: Polar answered 422: \(String(decoding: body, as: UTF8.self))") }
        return verdict(statusCode: statusCode, body: body, now: Date())
    }
}
