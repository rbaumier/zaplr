import SwiftUI

struct LicensePreferencesView: View {
    @State private var licenseKey: String = ""
    @State private var statusMessage: String = ""
    @State private var isValidating: Bool = false
    @State private var showSuccess: Bool = false
    @State private var showLicenseInput: Bool = false
    @State private var currentStatus: LicenseStatus?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("License")
                .font(.title2)
                .fontWeight(.semibold)

            // Current License Status
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Status:")
                        .fontWeight(.medium)

                    if let status = currentStatus {
                        statusBadge(for: status)
                    } else {
                        ProgressView()
                            .scaleEffect(0.7)
                    }
                }

                if let key = LicenseManager.shared.getLicenseKey() {
                    HStack {
                        Text("Key:")
                            .fontWeight(.medium)
                        Text(maskLicenseKey(key))
                            .font(.system(.body, design: .monospaced))
                    }
                }
            }
            .padding()
            .background(Color.gray.opacity(0.05))
            .clipShape(.rect(cornerRadius: 8))

            // License Input Section
            if shouldShowLicenseInput {
                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Text(hasLicense ? "Change License" : "Enter License Key")
                        .font(.headline)

                    TextField("Zaplr_xxxx-xxxx-xxxx-xxxx", text: $licenseKey)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .disabled(isValidating)

                    if !statusMessage.isEmpty {
                        Text(statusMessage)
                            .foregroundStyle(showSuccess ? .green : .red)
                            .font(.caption)
                    }

                    HStack(spacing: 12) {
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
                        .disabled(licenseKey.isEmpty || isValidating)

                        Button("Buy License") {
                            if let url = URL(string: PolarConfig.checkoutURL) {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        .buttonStyle(.link)
                    }
                }
            } else if hasLicense {
                Divider()

                HStack(spacing: 12) {
                    Button("Change License") {
                        showLicenseInput = true
                        licenseKey = ""
                        statusMessage = ""
                    }

                    Button("Deactivate License") {
                        LicenseManager.shared.clearLicenseKey()
                        showLicenseInput = false
                        Task {
                            await loadCurrentStatus()
                        }
                    }
                }
            }

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task {
            await loadCurrentStatus()
        }
    }

    private var hasLicense: Bool {
        LicenseManager.shared.getLicenseKey() != nil
    }

    private var shouldShowLicenseInput: Bool {
        !hasLicense || showLicenseInput
    }

    private func statusBadge(for status: LicenseStatus) -> some View {
        Group {
            switch status {
            case .valid, .validOffline:
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(status.displayMessage)
                        .foregroundStyle(.green)
                }

            case .trialActive(let days):
                HStack(spacing: 4) {
                    Image(systemName: "clock.fill")
                        .foregroundStyle(.secondary)
                    Text("Trial (\(days) day\(days == 1 ? "" : "s") remaining)")
                        .foregroundStyle(.secondary)
                }

            case .trialExpired:
                HStack(spacing: 4) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.red)
                    Text("Trial Expired")
                        .foregroundStyle(.red)
                }

            case .invalid(let message):
                HStack(spacing: 4) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.red)
                    Text(message)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func loadCurrentStatus() async {
        currentStatus = await LicenseManager.shared.checkLicenseStatus()
    }

    private func maskLicenseKey(_ key: String) -> String {
        let parts = key.split(separator: "-")
        guard parts.count == 5, parts[0].hasPrefix("Zaplr_") else { return key }
        let prefix = String(parts[0])
        return "\(prefix)-****-****-****-\(parts[4])"
    }

    private func validateLicense() {
        let trimmedKey = licenseKey.trimmingCharacters(in: .whitespaces)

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

                    Task {
                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                        await MainActor.run {
                            showLicenseInput = false
                            statusMessage = ""
                            Task {
                                await loadCurrentStatus()
                            }
                        }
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
