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
