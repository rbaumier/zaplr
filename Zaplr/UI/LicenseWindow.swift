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
                    .foregroundStyle(showSuccess ? .green : .red)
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
