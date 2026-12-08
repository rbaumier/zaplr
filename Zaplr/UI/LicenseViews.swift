import SwiftUI

/// Key field + Activate + Buy, shared by the license window and the preferences tab.
struct LicenseKeyForm: View {
    var onActivated: () -> Void

    @State private var key = ""
    @State private var message = ""
    @State private var isValidating = false
    @State private var succeeded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("ZAPLR-XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX", text: $key)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .disabled(isValidating)
            if !message.isEmpty {
                Text(message)
                    .foregroundStyle(succeeded ? .green : .red)
                    .font(.caption)
            }
            HStack(spacing: 12) {
                Button(action: activate) {
                    Group {
                        if isValidating { ProgressView().scaleEffect(0.7) } else { Text("Activate") }
                    }
                    .frame(width: 80)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(key.isEmpty || isValidating)
                Link("Buy License", destination: License.checkoutURL)
            }
        }
    }

    private func activate() {
        isValidating = true
        succeeded = false
        message = "Validating..."
        Task {
            let result = await License.activate(key)
            isValidating = false
            switch result {
            case .success:
                succeeded = true
                message = "License activated successfully!"
                try? await Task.sleep(for: .seconds(1.5))
                onActivated()
            case .failure(.invalidFormat):
                message = "Invalid license key format"
            case .failure(.rejected(let reason)):
                message = reason
            }
        }
    }
}

struct LicenseWindow: View {
    var onActivated: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Text("Enter License Key")
                .font(.title2)
                .fontWeight(.semibold)
            LicenseKeyForm {
                onActivated()
                dismiss()
            }
            .frame(width: 400)
            Button("Cancel") { dismiss() }
                .keyboardShortcut(.cancelAction)
        }
        .padding(30)
        .frame(width: 500)
    }
}

struct TrialExpiredPopup: View {
    var onOpenLicenseWindow: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "clock.badge.exclamationmark")
                .font(.system(size: 48))
                .foregroundStyle(.orange)
            VStack(spacing: 8) {
                Text("Your \(License.trialDays)-day trial has expired")
                    .font(.title2)
                    .fontWeight(.semibold)
                Text("Purchase a license to continue using Zaplr")
                    .foregroundStyle(.secondary)
            }
            VStack(spacing: 12) {
                Link(destination: License.checkoutURL) {
                    Text("Buy License").frame(maxWidth: .infinity).padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                Button {
                    dismiss()
                    onOpenLicenseWindow()
                } label: {
                    Text("I have a license").frame(maxWidth: .infinity).padding(.vertical, 8)
                }
                .buttonStyle(.bordered)
            }
            .controlSize(.large)
            .frame(width: 280)
        }
        .padding(40)
        .frame(width: 400)
    }
}

struct LicensePreferencesView: View {
    @State private var status: LicenseStatus?
    @State private var key = License.storedKey
    @State private var isChangingKey = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("License")
                .font(.title2)
                .fontWeight(.semibold)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Status:").fontWeight(.medium)
                    if let status { badge(status) } else { ProgressView().scaleEffect(0.7) }
                }
                if let key {
                    HStack {
                        Text("Key:").fontWeight(.medium)
                        Text(License.masked(key)).font(.system(.body, design: .monospaced))
                    }
                }
            }
            .padding()
            .background(Color.gray.opacity(0.05), in: .rect(cornerRadius: 8))

            Divider()
            if key == nil || isChangingKey {
                Text(key == nil ? "Enter License Key" : "Change License").font(.headline)
                LicenseKeyForm { Task { await reload() } }
            } else {
                HStack(spacing: 12) {
                    Button("Change License") { isChangingKey = true }
                    Button("Deactivate License") {
                        License.removeKey()
                        Task { await reload() }
                    }
                }
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task { await reload() }
    }

    private func reload() async {
        isChangingKey = false
        key = License.storedKey
        status = await License.status()
    }

    private func badge(_ status: LicenseStatus) -> some View {
        let (icon, color): (String, Color) = switch status {
        case .valid, .validOffline: ("checkmark.circle.fill", .green)
        case .trialActive: ("clock.fill", .secondary)
        case .trialExpired, .invalid: ("xmark.circle.fill", .red)
        }
        return Label(status.displayMessage, systemImage: icon).foregroundStyle(color)
    }
}
