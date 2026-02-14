import Foundation
import CoreGraphics

/// Centralized constants for Zaplr application
/// Provides configuration values used across multiple components
enum Constants {

    // MARK: - File Paths

    /// Debug log file path (used by Logger)
    static let debugLogPath = "/tmp/zaplr-debug.log"

    /// Test action log path
    static let testLogPath = "/tmp/zaplr-test-actions.log"

    /// Rust input data debug file
    static let rustInputDebugPath = "/tmp/zaplr-rust-input.json"

    // MARK: - Filtering & Detection Thresholds

    /// Minimum Y coordinate for Finder main content area
    /// Elements above this are considered toolbar/sidebar
    static let finderMainContentMinY: CGFloat = 100

    /// Minimum Y coordinate for Google Search results
    /// Results appear below search bar and filters
    static let googleSearchResultsMinY: CGFloat = 200

    /// Minimum X coordinate for Google Search main content column
    static let googleSearchMainContentMinX: CGFloat = 100

    /// Maximum X coordinate for Google Search main content column
    static let googleSearchMainContentMaxX: CGFloat = 900

    // MARK: - Performance & Timing

    /// Default extraction timeout in seconds
    static let defaultExtractionTimeout: TimeInterval = 2.0

    /// AX element cache time-to-live in seconds
    static let axCacheTTL: TimeInterval = 5.0

    /// Default delay for operations in milliseconds
    static let defaultOperationDelayMs: Int = 100

    // MARK: - UI Constants

    /// Default overlay window opacity
    static let overlayOpacity: Double = 0.95

    /// Overlay fade animation duration
    static let overlayFadeDuration: TimeInterval = 0.15

    /// Maximum label text length before truncation
    static let maxLabelTextLength: Int = 50

    /// Default label padding
    static let defaultLabelPadding: CGFloat = 8.0

    // MARK: - Search & Matching

    /// Maximum number of fuzzy match results
    static let maxFuzzyMatchResults: Int = 50

    /// Minimum search query length for filtering
    static let minSearchQueryLength: Int = 1

    // MARK: - Trial & Licensing

    /// Default trial days
    static let defaultTrialDays: Int = 15

    /// License validation endpoint timeout
    static let licenseValidationTimeout: TimeInterval = 10.0

    // MARK: - Click Handling

    /// Padding from element edges for safe click points (pixels)
    static let clickSafePadding: CGFloat = 5.0

    /// Delay between triple-click actions (seconds)
    static let tripleClickDelay: TimeInterval = 0.015

    /// Delay for app activation before click (seconds)
    static let appActivationDelay: TimeInterval = 0.05

    // MARK: - Overlay Dimensions

    /// Width of the search overlay window
    static let overlayWidth: CGFloat = 200

    /// Height of the search overlay window
    static let overlayHeight: CGFloat = 500

    // MARK: - Supported Applications

    /// List of supported browser bundle identifiers
    static let supportedBrowsers = [
        "com.apple.Safari",
        "com.google.Chrome",
        "com.microsoft.edgemac",
        "org.mozilla.firefox",
        "com.brave.Browser",
        "com.vivaldi.Vivaldi",
        "company.thebrowser.Browser",      // Arc
        "company.thebrowser.dia",          // Dia
        "app.zen-browser.zen",             // Zen Browser
        "net.imput.helium",                // Helium
        "com.operasoftware.Opera",         // Opera
        "org.chromium.Chromium"            // Chromium
    ]

    /// Pre-computed set for O(1) browser lookup
    static let supportedBrowserSet = Set(supportedBrowsers)

    // MARK: - Label Layout

    static let labelHorizontalPadding: CGFloat = 12
    static let labelVerticalPadding: CGFloat = 2

    // MARK: - Known Application Bundle IDs

    /// Bundle ID for macOS Finder
    static let finderBundleID = "com.apple.finder"

    /// Bundle ID for Slack
    static let slackBundleID = "com.tinyspeck.slackmacgap"
}
