import SwiftUI

struct ErrorView: View {
    let error: AccessibilityError
    var onOpenPreferences: () -> Void
    var onRetry: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: errorIcon)
                .font(.system(size: 48))
                .foregroundColor(.red)

            Text(errorTitle)
                .font(.headline)

            Text(errorMessage)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            HStack(spacing: 12) {
                if error == .permissionDenied {
                    Button("Open System Preferences") {
                        onOpenPreferences()
                    }
                    .buttonStyle(.borderedProminent)
                }

                Button("Retry") {
                    onRetry()
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(width: 400, height: 300)
        .background(
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
        )
        .cornerRadius(16)
        .shadow(radius: 20)
    }

    private var errorIcon: String {
        switch error {
        case .permissionDenied:
            return "lock.shield"
        case .noFocusedApp:
            return "app.dashed"
        case .extractionTimeout:
            return "clock.badge.exclamationmark"
        }
    }

    private var errorTitle: String {
        switch error {
        case .permissionDenied:
            return "Accessibility Permission Required"
        case .noFocusedApp:
            return "No Application Focused"
        case .extractionTimeout:
            return "Extraction Timeout"
        }
    }

    private var errorMessage: String {
        switch error {
        case .permissionDenied:
            return "Zaplr needs accessibility access to detect UI elements. Please grant permission in System Preferences > Privacy & Security > Accessibility."
        case .noFocusedApp:
            return "No application window is currently focused. Please focus an application window and try again."
        case .extractionTimeout:
            return "The application took too long to respond. The window may be too complex or the app doesn't support accessibility."
        }
    }
}
