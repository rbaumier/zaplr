import SwiftUI

struct ErrorView: View {
    let error: AccessibilityError
    var onOpenPreferences: () -> Void
    var onRetry: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: errorIcon)
                .font(.system(size: 48))
                .foregroundStyle(.red)

            Text(errorTitle)
                .font(.headline)

            Text(errorMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
        .clipShape(.rect(cornerRadius: 16))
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
        case .invalidElement:
            return "exclamationmark.triangle"
        case .attributeAccessFailed:
            return "xmark.circle"
        case .systemError:
            return "exclamationmark.octagon"
        case .memoryPressure:
            return "memorychip"
        case .targetAppNotRunning, .targetAppTerminated:
            return "app.dashed"
        case .cacheExpired, .cacheCorrupted:
            return "arrow.clockwise"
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
        case .invalidElement:
            return "Invalid Element"
        case .attributeAccessFailed:
            return "Attribute Access Failed"
        case .systemError:
            return "System Error"
        case .memoryPressure:
            return "Memory Pressure"
        case .targetAppNotRunning:
            return "Application Not Running"
        case .targetAppTerminated:
            return "Application Terminated"
        case .cacheExpired:
            return "Cache Expired"
        case .cacheCorrupted:
            return "Cache Corrupted"
        }
    }

    private var errorMessage: String {
        // Use the localized description from the error itself
        return error.localizedDescription
    }
}
