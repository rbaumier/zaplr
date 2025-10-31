# Licensing System Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Implement a 15-day trial system with Polar.sh license validation for Zaplr macOS app.

**Architecture:** Filesystem metadata (Application Support folder creation date) serves as the single source of truth for trial start date. License validation uses Polar.sh API with graceful offline fallback. No server-side validation required - licenses are validated directly against Polar API from the macOS app.

**Tech Stack:** Swift, SwiftUI, Polar.sh REST API, macOS FileManager for metadata

---

## Task 1: Create Polar Configuration

**Files:**
- Create: `Zaplr/Core/PolarConfig.swift`

**Step 1: Create configuration struct**

```swift
import Foundation

struct PolarConfig {
    static let organizationID = "rbaumier"
    static let checkoutURL = "https://polar.sh/rbaumier/products/zaplr-license"
    static let validationURL = "https://api.polar.sh/v1/customer-portal/license-keys/validate"
    static let licenseKeyPrefix = "Zaplr_"
}
```

**Step 2: Add to Xcode project**

Either:
- Open Xcode → Right-click Zaplr/Core → Add Files → Select PolarConfig.swift
- Or use the existing `add_files_to_xcode.py` script

**Step 3: Verify build**

Run: `xcodebuild -scheme Zaplr -configuration Debug build -derivedDataPath build 2>&1 | grep -i error`
Expected: No errors, file compiles

**Step 4: Commit**

```bash
git add Zaplr/Core/PolarConfig.swift
git commit -m "feat(license): add Polar.sh configuration"
```

---

## Task 2: Create License Status Enum

**Files:**
- Modify: `Zaplr/Core/LicenseManager.swift` (create new file)

**Step 1: Create LicenseStatus enum**

```swift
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
```

**Step 2: Build verification**

Run: `xcodebuild -scheme Zaplr -configuration Debug build -derivedDataPath build 2>&1 | tail -5`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Zaplr/Core/LicenseManager.swift
git commit -m "feat(license): add LicenseStatus enum"
```

---

## Task 3: Implement Filesystem Trial Detection

**Files:**
- Modify: `Zaplr/Core/LicenseManager.swift`

**Step 1: Add filesystem helper methods**

```swift
class LicenseManager {
    static let shared = LicenseManager()
    private init() {}

    private var appSupportDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    private var zaplrDir: URL {
        appSupportDir.appendingPathComponent("Zaplr")
    }

    private var validationFile: URL {
        zaplrDir.appendingPathComponent(".do_not_remove")
    }

    private func ensureAppSupportDirectoryExists() {
        if !FileManager.default.fileExists(atPath: zaplrDir.path) {
            try? FileManager.default.createDirectory(at: zaplrDir, withIntermediateDirectories: true)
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
```

**Step 2: Build and verify**

Run: `xcodebuild -scheme Zaplr -configuration Debug build -derivedDataPath build 2>&1 | tail -5`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Zaplr/Core/LicenseManager.swift
git commit -m "feat(license): add filesystem-based trial date detection"
```

---

## Task 4: Implement License Key Storage

**Files:**
- Modify: `Zaplr/Core/LicenseManager.swift`

**Step 1: Add UserDefaults helpers**

```swift
extension LicenseManager {
    private enum Keys {
        static let licenseKey = "license_key"
    }

    func saveLicenseKey(_ key: String) {
        UserDefaults.standard.set(key, forKey: Keys.licenseKey)
    }

    func getLicenseKey() -> String? {
        return UserDefaults.standard.string(forKey: Keys.licenseKey)
    }

    func clearLicenseKey() {
        UserDefaults.standard.removeObject(forKey: Keys.licenseKey)
    }

    func validateLicenseKeyFormat(_ key: String) -> Bool {
        // Format: Zaplr_xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
        let pattern = "^Zaplr_[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$"
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return false
        }
        let range = NSRange(key.startIndex..., in: key)
        return regex.firstMatch(in: key, range: range) != nil
    }
}
```

**Step 2: Build verification**

Run: `xcodebuild -scheme Zaplr -configuration Debug build -derivedDataPath build 2>&1 | tail -5`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Zaplr/Core/LicenseManager.swift
git commit -m "feat(license): add license key storage and format validation"
```

---

## Task 5: Implement Validation File Management

**Files:**
- Modify: `Zaplr/Core/LicenseManager.swift`

**Step 1: Add validation date helpers**

```swift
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
```

**Step 2: Build verification**

Run: `xcodebuild -scheme Zaplr -configuration Debug build -derivedDataPath build 2>&1 | tail -5`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Zaplr/Core/LicenseManager.swift
git commit -m "feat(license): add validation timestamp tracking via filesystem"
```

---

## Task 6: Implement Polar API Validation

**Files:**
- Modify: `Zaplr/Core/LicenseManager.swift`

**Step 1: Add async validation method**

```swift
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
```

**Step 2: Build verification**

Run: `xcodebuild -scheme Zaplr -configuration Debug build -derivedDataPath build 2>&1 | tail -5`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Zaplr/Core/LicenseManager.swift
git commit -m "feat(license): implement Polar.sh API validation with offline fallback"
```

---

## Task 7: Implement Main License Check Logic

**Files:**
- Modify: `Zaplr/Core/LicenseManager.swift`

**Step 1: Add checkLicenseStatus method**

```swift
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
```

**Step 2: Build verification**

Run: `xcodebuild -scheme Zaplr -configuration Debug build -derivedDataPath build 2>&1 | tail -5`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Zaplr/Core/LicenseManager.swift
git commit -m "feat(license): implement main license status check logic"
```

---

## Task 8: Create License Entry Window UI

**Files:**
- Create: `Zaplr/UI/LicenseWindow.swift`

**Step 1: Create SwiftUI window view**

```swift
import SwiftUI

struct LicenseWindow: View {
    @State private var licenseKey: String = ""
    @State private var statusMessage: String = ""
    @State private var isValidating: Bool = false
    @State private var showSuccess: Bool = false
    @Environment(\.dismiss) private var dismiss

    var onLicenseActivated: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Text("Enter License Key")
                .font(.title2)
                .fontWeight(.semibold)

            TextField("Zaplr_xxxx-xxxx-xxxx-xxxx", text: $licenseKey)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .frame(width: 400)
                .disabled(isValidating)

            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .foregroundColor(showSuccess ? .green : .red)
                    .font(.caption)
            }

            HStack(spacing: 12) {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(action: validateLicense) {
                    if isValidating {
                        ProgressView()
                            .scaleEffect(0.7)
                            .frame(width: 80)
                    } else {
                        Text("Activate")
                            .frame(width: 80)
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(licenseKey.isEmpty || isValidating)
            }

            Divider()
                .padding(.vertical, 4)

            Button("Buy License") {
                if let url = URL(string: PolarConfig.checkoutURL) {
                    NSWorkspace.shared.open(url)
                }
            }
            .buttonStyle(.link)
        }
        .padding(30)
        .frame(width: 500)
    }

    private func validateLicense() {
        let trimmedKey = licenseKey.trimmingCharacters(in: .whitespaces)

        // Validate format first
        guard LicenseManager.shared.validateLicenseKeyFormat(trimmedKey) else {
            statusMessage = "Invalid license key format"
            showSuccess = false
            return
        }

        isValidating = true
        statusMessage = "Validating..."
        showSuccess = false

        Task {
            let status = await LicenseManager.shared.validateLicenseWithPolar(trimmedKey)

            await MainActor.run {
                isValidating = false

                switch status {
                case .valid, .validOffline:
                    LicenseManager.shared.saveLicenseKey(trimmedKey)
                    statusMessage = "License activated successfully!"
                    showSuccess = true

                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        onLicenseActivated()
                        dismiss()
                    }

                case .invalid(let message):
                    statusMessage = message
                    showSuccess = false

                default:
                    statusMessage = "Validation failed"
                    showSuccess = false
                }
            }
        }
    }
}
```

**Step 2: Add to Xcode project**

Add file to Zaplr/UI folder in Xcode project.

**Step 3: Build verification**

Run: `xcodebuild -scheme Zaplr -configuration Debug build -derivedDataPath build 2>&1 | tail -5`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Zaplr/UI/LicenseWindow.swift
git commit -m "feat(license): add license entry window UI"
```

---

## Task 9: Create Trial Expired Popup UI

**Files:**
- Create: `Zaplr/UI/TrialExpiredPopup.swift`

**Step 1: Create popup view**

```swift
import SwiftUI

struct TrialExpiredPopup: View {
    @Environment(\.dismiss) private var dismiss
    var onOpenLicenseWindow: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "clock.badge.exclamationmark")
                .font(.system(size: 48))
                .foregroundColor(.orange)

            VStack(spacing: 8) {
                Text("Your 15-day trial has expired")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text("Purchase a license to continue using Zaplr")
                    .font(.body)
                    .foregroundColor(.secondary)
            }

            VStack(spacing: 12) {
                Button(action: {
                    if let url = URL(string: PolarConfig.checkoutURL) {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    Text("Buy License")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button(action: {
                    dismiss()
                    onOpenLicenseWindow()
                }) {
                    Text("I have a license")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .frame(width: 280)
        }
        .padding(40)
        .frame(width: 400)
    }
}
```

**Step 2: Add to Xcode project**

Add file to Zaplr/UI folder in Xcode project.

**Step 3: Build verification**

Run: `xcodebuild -scheme Zaplr -configuration Debug build -derivedDataPath build 2>&1 | tail -5`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Zaplr/UI/TrialExpiredPopup.swift
git commit -m "feat(license): add trial expired popup UI"
```

---

## Task 10: Integrate License Check in ZaplrApp

**Files:**
- Modify: `Zaplr/ZaplrApp.swift`

**Step 1: Add license state properties**

Find the `@State` properties in ZaplrApp and add:

```swift
@State private var licenseStatus: LicenseStatus = .trialActive(daysRemaining: 15)
@State private var showLicenseWindow = false
@State private var showTrialExpiredPopup = false
```

**Step 2: Add license check on app launch**

In the `init()` or in `.onAppear` of the main view, add:

```swift
.task {
    licenseStatus = await LicenseManager.shared.checkLicenseStatus()
}
```

**Step 3: Modify hotkey handler**

Find the hotkey handler code (where `handleHotkey()` or similar is called) and wrap with license check:

```swift
func handleHotkey() {
    if licenseStatus.isBlocked {
        showTrialExpiredPopup = true
        return
    }

    // Existing overlay logic
    // ... rest of the hotkey code
}
```

**Step 4: Add window sheets**

Add these modifiers to the main app view:

```swift
.sheet(isPresented: $showLicenseWindow) {
    LicenseWindow {
        Task {
            licenseStatus = await LicenseManager.shared.checkLicenseStatus()
        }
    }
}
.sheet(isPresented: $showTrialExpiredPopup) {
    TrialExpiredPopup {
        showLicenseWindow = true
    }
}
```

**Step 5: Build and test**

Run: `./build.sh`
Expected: App builds and runs

Test:
1. Launch app - should show trial active
2. Press hotkey - overlay should appear (trial active)

**Step 6: Commit**

```bash
git add Zaplr/ZaplrApp.swift
git commit -m "feat(license): integrate license check in app launch and hotkey"
```

---

## Task 11: Add Menu Bar License Status

**Files:**
- Modify: `Zaplr/ZaplrApp.swift` (or wherever menu is defined)

**Step 1: Add menu items**

In the menu bar setup, add:

```swift
Menu("License") {
    Text(licenseStatus.displayMessage)
        .disabled(true)

    Divider()

    Button("Enter License...") {
        showLicenseWindow = true
    }

    Button("Buy License") {
        if let url = URL(string: PolarConfig.checkoutURL) {
            NSWorkspace.shared.open(url)
        }
    }

    if LicenseManager.shared.getLicenseKey() != nil {
        Divider()

        Button("Remove License") {
            LicenseManager.shared.clearLicenseKey()
            Task {
                licenseStatus = await LicenseManager.shared.checkLicenseStatus()
            }
        }
    }
}
```

**Step 2: Build and test**

Run: `./build.sh`

Test:
1. Check menu bar shows "License" menu
2. Verify status displays correctly
3. Test "Enter License..." opens window

**Step 3: Commit**

```bash
git add Zaplr/ZaplrApp.swift
git commit -m "feat(license): add license menu with status and actions"
```

---

## Task 12: Manual Testing Checklist

**No automated tests for this task - manual verification only**

**Test Scenario 1: Fresh Install (Trial)**

1. Delete `~/Library/Application Support/Zaplr/`
2. Launch Zaplr
3. Verify: Menu shows "Trial: 15 days remaining"
4. Press hotkey
5. Verify: Overlay appears normally

**Test Scenario 2: Trial Expiry Simulation**

1. Locate `~/Library/Application Support/Zaplr/`
2. Run: `touch -t 202501010000 ~/Library/Application\ Support/Zaplr/`
3. Relaunch Zaplr
4. Verify: Menu shows "Trial expired"
5. Press hotkey
6. Verify: Trial expired popup appears instead of overlay

**Test Scenario 3: License Activation (will fail without real key)**

1. Click "I have a license" in popup
2. Enter invalid format key: "abc123"
3. Verify: Error "Invalid license key format"
4. Enter valid format but fake key: "Zaplr_12345678-1234-1234-1234-123456789012"
5. Click "Activate"
6. Verify: Shows "Invalid or revoked license" (Polar API rejects)

**Test Scenario 4: Buy License Flow**

1. Click "Buy License" button
2. Verify: Browser opens to Polar checkout page
3. Verify: URL contains "rbaumier/products/zaplr-license"

**Test Scenario 5: Offline Mode (requires real license first)**

*This test requires purchasing a real license from Polar first*

1. Activate valid license while online
2. Verify: Menu shows "Licensed"
3. Disconnect internet (turn off WiFi)
4. Relaunch Zaplr
5. Verify: Menu shows "Licensed (offline, last validated: [date])"
6. Press hotkey
7. Verify: Overlay works normally

**Test Scenario 6: Menu Actions**

1. Open License menu
2. Verify: Shows current status
3. Click "Enter License..."
4. Verify: License window opens
5. Close window
6. Click "Buy License"
7. Verify: Browser opens to Polar

**Step 1: Document test results**

Create file `docs/testing/license-system-manual-tests.md` with results.

**Step 2: Commit test documentation**

```bash
git add docs/testing/license-system-manual-tests.md
git commit -m "docs: add manual test results for license system"
```

---

## Task 13: Update Documentation

**Files:**
- Create: `docs/LICENSE_SYSTEM.md`

**Step 1: Create documentation**

```markdown
# License System Architecture

## Overview

Zaplr uses a 15-day trial system backed by Polar.sh for license management.

## How It Works

### Trial Period
- Trial starts on first app launch
- Trial duration is determined by the creation date of `~/Library/Application Support/Zaplr/`
- No server communication during trial
- After 15 days, the app enters locked mode

### License Validation
- Licenses are purchased through Polar.sh
- Users receive license keys via email (format: `Zaplr_xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`)
- License validation happens on app launch via Polar.sh API
- Offline grace period: unlimited (app works offline if previously validated)

### Data Storage
- **Trial start date**: Filesystem metadata (`~/Library/Application Support/Zaplr/` creation date)
- **Last validation**: Filesystem metadata (`~/Library/Application Support/Zaplr/.do_not_remove` modification date)
- **License key**: UserDefaults (`license_key`)

### Security Approach
- Filesystem metadata is harder to manipulate than UserDefaults
- Permissive error handling (network errors allow offline usage)
- Clock manipulation detection disabled (permissive approach)
- Accepts edge cases (e.g., folder deletion resets trial)

## Polar.sh Configuration

- Organization ID: `rbaumier`
- Checkout URL: `https://polar.sh/rbaumier/products/zaplr-license`
- API Validation: `POST https://api.polar.sh/v1/customer-portal/license-keys/validate`

## Device Management

Users can manage their license activations through Polar.sh customer portal:
- View active devices
- Deactivate devices
- See license expiration (if applicable)

## Edge Cases

See `docs/plans/2025-10-21-licensing-system.md` for complete edge case documentation.
```

**Step 2: Commit documentation**

```bash
git add docs/LICENSE_SYSTEM.md
git commit -m "docs: add license system architecture documentation"
```

---

## Post-Implementation Checklist

- [ ] All files compile without errors
- [ ] Manual tests pass (scenarios 1-6)
- [ ] Menu bar shows license status
- [ ] Hotkey blocked when trial expired
- [ ] License window opens and validates format
- [ ] Buy license button opens Polar checkout
- [ ] Documentation created
- [ ] All commits pushed to feature branch

## Notes for Future Enhancement

- **Automated Tests**: Consider adding unit tests for LicenseManager logic (filesystem mocking, date calculations)
- **Analytics**: Could add telemetry to track trial→purchase conversion (requires user consent)
- **Notifications**: Could show reminder at 3 days, 1 day before trial expires
- **Activation Limits**: Polar.sh supports limiting devices per license - configure in Polar dashboard
