import Foundation

/// Centralized keyboard event coordination
/// Manages state and provides single source of truth for keyboard event interception decisions
class KeyboardEventManager {
    static let shared = KeyboardEventManager()

    // MARK: - State

    /// Whether the preferences window is currently open
    private(set) var isPreferencesOpen = false {
        didSet {
            if oldValue != isPreferencesOpen {
                debugLog("🎹 KeyboardEventManager: Preferences \(isPreferencesOpen ? "OPEN" : "CLOSED")")
            }
        }
    }

    /// Whether the overlay window is currently visible
    private(set) var isOverlayVisible = false {
        didSet {
            if oldValue != isOverlayVisible {
                debugLog("🎹 KeyboardEventManager: Overlay \(isOverlayVisible ? "VISIBLE" : "HIDDEN")")
            }
        }
    }

    // MARK: - Initialization

    private init() {
        debugLog("🎹 KeyboardEventManager initialized")
    }

    // MARK: - State Management

    /// Update preferences window state
    func setPreferencesOpen(_ open: Bool) {
        isPreferencesOpen = open
    }

    /// Update overlay visibility state
    func setOverlayVisible(_ visible: Bool) {
        isOverlayVisible = visible
    }

    // MARK: - Decision Logic

    /// Determines if keyboard shortcuts should be intercepted
    /// - Returns: true if shortcuts should be intercepted, false otherwise
    func shouldInterceptShortcuts() -> Bool {
        let shouldIntercept = isOverlayVisible && !isPreferencesOpen

        if !shouldIntercept {
            debugLog("🎹 NOT intercepting shortcuts: overlay=\(isOverlayVisible), prefs=\(isPreferencesOpen)")
        }

        return shouldIntercept
    }

    /// Determines if keyboard shortcuts should be intercepted (with context for logging)
    /// - Parameter context: Description of where this check is happening
    /// - Returns: true if shortcuts should be intercepted, false otherwise
    func shouldInterceptShortcuts(context: String) -> Bool {
        let shouldIntercept = isOverlayVisible && !isPreferencesOpen

        if !shouldIntercept {
            debugLog("🎹 [\(context)] NOT intercepting: overlay=\(isOverlayVisible), prefs=\(isPreferencesOpen)")
        }

        return shouldIntercept
    }

    // MARK: - Reset

    /// Reset all state (useful for testing)
    func reset() {
        isPreferencesOpen = false
        isOverlayVisible = false
        debugLog("🎹 KeyboardEventManager reset")
    }
}
