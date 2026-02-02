import Foundation
import Security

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

enum LicenseActivationResult {
    case success
    case invalidFormat
    case failed(String)
}

class LicenseManager {
    static let shared = LicenseManager()

    private static let keychainService = "app.zaplr.license"
    private static let keychainAccount = "license-key"

    private init() {
        migrateFromUserDefaults()
    }

    private var appSupportDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    private var zaplrDir: URL {
        appSupportDir.appendingPathComponent("Zaplr")
    }

    private var validationFile: URL {
        zaplrDir.appendingPathComponent(".do_not_remove")
    }

    func ensureAppSupportDirectoryExists() {
        if !FileManager.default.fileExists(atPath: zaplrDir.path) {
            try? FileManager.default.createDirectory(at: zaplrDir, withIntermediateDirectories: true)
            // Create marker file on first run
            try? "".write(to: validationFile, atomically: true, encoding: .utf8)
        }
    }

    func getTrialStartDate() -> Date? {
        ensureAppSupportDirectoryExists()

        guard let attrs = try? FileManager.default.attributesOfItem(atPath: zaplrDir.path),
              let creationDate = attrs[.creationDate] as? Date else {
            return nil
        }

        return creationDate
    }

    func getDaysSinceTrialStart() -> Int? {
        guard let startDate = getTrialStartDate() else {
            return nil
        }

        let days = Calendar.current.dateComponents([.day], from: startDate, to: Date()).day
        return days
    }
}

extension LicenseManager {
    private enum Keys {
        static let licenseKey = "license_key"
    }

    func saveLicenseKey(_ key: String) {
        _ = saveLicenseKeyToKeychain(key)
    }

    func getLicenseKey() -> String? {
        return loadLicenseKeyFromKeychain()
    }

    func clearLicenseKey() {
        deleteLicenseKeyFromKeychain()
    }

    func validateLicenseKeyFormat(_ key: String) -> Bool {
        // Format: ZAPLR-xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
        let pattern = "^ZAPLR-[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$"
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return false
        }
        let range = NSRange(key.startIndex..., in: key)
        return regex.firstMatch(in: key, range: range) != nil
    }

    // MARK: - Keychain helpers

    private func saveLicenseKeyToKeychain(_ key: String) -> Bool {
        let data = Data(key.utf8)

        // Delete existing item first
        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.keychainService,
            kSecAttrAccount as String: Self.keychainAccount
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        // Add new item
        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.keychainService,
            kSecAttrAccount as String: Self.keychainAccount,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        return status == errSecSuccess
    }

    private func loadLicenseKeyFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.keychainService,
            kSecAttrAccount as String: Self.keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func deleteLicenseKeyFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.keychainService,
            kSecAttrAccount as String: Self.keychainAccount
        ]
        SecItemDelete(query as CFDictionary)
    }

    // MARK: - Migration

    private func migrateFromUserDefaults() {
        guard let legacyKey = UserDefaults.standard.string(forKey: Keys.licenseKey) else { return }
        _ = saveLicenseKeyToKeychain(legacyKey)
        UserDefaults.standard.removeObject(forKey: Keys.licenseKey)
    }
}

extension LicenseManager {
    func recordValidation() {
        ensureAppSupportDirectoryExists()
        try? "".write(to: validationFile, atomically: true, encoding: .utf8)
    }

    func getLastValidationDate() -> Date? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: validationFile.path),
              let modDate = attrs[.modificationDate] as? Date else {
            return nil
        }
        return modDate
    }
}

extension LicenseManager {
    func validateLicenseWithPolar(_ key: String) async -> LicenseStatus {
        var request = URLRequest(url: URL(string: PolarConfig.validationURL)!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "key": key,
            "organization_id": PolarConfig.organizationID
        ]

        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (_, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                // Network error - use offline mode if possible
                if let lastValidation = getLastValidationDate() {
                    return .validOffline(lastValidated: lastValidation)
                }
                return .invalid(message: "Unable to validate license")
            }

            switch httpResponse.statusCode {
            case 200:
                recordValidation()
                return .valid

            case 403, 401:
                return .invalid(message: "Invalid or revoked license")

            case 429:
                // Rate limited - use offline if possible
                if let lastValidation = getLastValidationDate() {
                    return .validOffline(lastValidated: lastValidation)
                }
                return .invalid(message: "Too many validation attempts")

            default:
                // Server error - permissive fallback
                if let lastValidation = getLastValidationDate() {
                    return .validOffline(lastValidated: lastValidation)
                }
                return .invalid(message: "Validation service unavailable")
            }
        } catch {
            // Network error - offline mode
            if let lastValidation = getLastValidationDate() {
                return .validOffline(lastValidated: lastValidation)
            }
            return .invalid(message: "No internet connection")
        }
    }
}

extension LicenseManager {
    func activateLicense(key: String) async -> LicenseActivationResult {
        let trimmedKey = key.trimmingCharacters(in: .whitespaces)

        guard validateLicenseKeyFormat(trimmedKey) else {
            return .invalidFormat
        }

        let status = await validateLicenseWithPolar(trimmedKey)

        switch status {
        case .valid, .validOffline:
            saveLicenseKey(trimmedKey)
            return .success
        case .invalid(let message):
            return .failed(message)
        default:
            return .failed("Validation failed")
        }
    }
}

extension LicenseManager {
    func checkLicenseStatus() async -> LicenseStatus {
        // Check if license key exists
        if let licenseKey = getLicenseKey() {
            return await validateLicenseWithPolar(licenseKey)
        }

        // No license - check trial
        guard let daysElapsed = getDaysSinceTrialStart() else {
            // Couldn't determine trial start - allow usage (permissive)
            return .trialActive(daysRemaining: 15)
        }

        let trialDays = 15
        if daysElapsed < trialDays {
            return .trialActive(daysRemaining: trialDays - daysElapsed)
        } else {
            return .trialExpired
        }
    }
}
