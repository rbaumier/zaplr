import SwiftUI
import AppKit

struct AboutPreferencesView: View {
    private let appName = "ZAPLR"
    private let version: String = {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.1"
    }()
    private let supportEmail = "support@zaplr.app"

    @State private var showCopiedMessage = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 16) {
                // App logo
                if let logoImage = NSImage(named: "logo-zaplr") ?? NSImage(contentsOfFile: "/Users/rbaumier/www/zaplr/logo-zaplr.png") {
                    Image(nsImage: logoImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 80, height: 80)
                } else {
                    Image(systemName: "app.fill")
                        .font(.system(size: 64))
                        .foregroundColor(.accentColor)
                }

                Text(appName)
                    .font(.title)
                    .fontWeight(.bold)

                Text("Version \(version)")
                    .font(.body)
                    .foregroundColor(.secondary)
            }

            Divider()
                .padding(.horizontal, 60)

            VStack(spacing: 12) {
                Text("Support")
                    .font(.headline)

                Button(action: {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(supportEmail, forType: .string)
                    showCopiedMessage = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        showCopiedMessage = false
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "envelope.fill")
                        Text(supportEmail)
                    }
                }
                .buttonStyle(.link)

                if showCopiedMessage {
                    Text("✓ Email copied to clipboard")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }

            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
