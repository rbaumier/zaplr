import SwiftUI
import Carbon
import Sparkle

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
        "net.imput.helium"                 // Helium
    ]

    // MARK: - Known Application Bundle IDs

    /// Bundle ID for macOS Finder
    static let finderBundleID = "com.apple.finder"

    /// Bundle ID for Slack
    static let slackBundleID = "com.tinyspeck.slackmacgap"
}

/// Centralized logging utility for Zaplr
/// Provides thread-safe file-based logging with timestamps
///
/// Thread-safety: All file operations are serialized via a DispatchQueue.
/// The serial queue ensures that seekToEndOfFile() + write() operations
/// are atomic within this process, preventing interleaved output.
class Logger {
    // Singleton instance
    static let shared = Logger()

    // Log file path (from Constants)
    private let logPath = Constants.debugLogPath

    // Queue for thread-safe file operations
    private let queue = DispatchQueue(label: "com.zaplr.logger", qos: .utility)

    // Lock for protecting dateFormatter access
    private let formatterLock = NSLock()

    // Date formatter (NOT thread-safe, must be protected by lock)
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter
    }()

    private init() {}

    /// Log a message to the debug log file
    /// - Parameter message: The message to log
    func log(_ message: String) {
        // Capture timestamp on calling thread with lock protection
        formatterLock.lock()
        let timestamp = dateFormatter.string(from: Date())
        formatterLock.unlock()

        // Build log message (no heap allocations during strdup phase)
        let logMessage = "[\(timestamp)] \(message)\n"

        // File I/O on background queue
        queue.async {
            guard let data = logMessage.data(using: .utf8) else { return }

            if FileManager.default.fileExists(atPath: Constants.debugLogPath) {
                // Append to existing file
                if let fileHandle = FileHandle(forWritingAtPath: Constants.debugLogPath) {
                    fileHandle.seekToEndOfFile()
                    fileHandle.write(data)
                    fileHandle.closeFile()
                }
            } else {
                // Create new file
                try? data.write(to: URL(fileURLWithPath: Constants.debugLogPath))
            }
        }
    }
}

/// Global convenience function for logging
/// Maintains backward compatibility with existing code
func debugLog(_ message: String) {
    Logger.shared.log(message)
}

@main
struct ZaplrApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Preferences...") {
                    appDelegate.openPreferences()
                }
                // CMD+comma handled by CGEventTap in HotkeyManager for system-wide interception
            }
        }
    }
}

enum ClickType {
    case normal         // Normal click
    case cmdClick       // Cmd+click (open in new tab/window)
    case rightClick     // Right-click (context menu)
}

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    let menuBarManager = MenuBarManager()
    let hotkeyManager = HotkeyManager()
    let overlayController = SearchInputWindowController()

    // Sparkle updater controller
    let updaterController = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)

    // Services
    private let clickHandler = ClickHandler()
    private let keyboardRouter = KeyboardEventRouter()

    // License state
    var licenseStatus: LicenseStatus = .trialActive(daysRemaining: 15)
    var showLicenseWindow = false
    var showTrialExpiredPopup = false

    // Preferences window
    var preferencesWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Set to .accessory to hide from Dock and Cmd+Tab
        // while still allowing windows and keyboard focus
        NSApp.setActivationPolicy(.accessory)

        // Initialize test environment (detects -isTesting argument)
        let testEnv = TestingEnvironment.shared
        if testEnv.isTestMode {
            debugLog("🧪 Test mode detected - actions will be logged")
        }

        // Log app launch for testing
        EventLogger.shared.log(.appLaunched)

        menuBarManager.setup()
        menuBarManager.onQuitClicked = {
            NSApp.terminate(nil)
        }
        menuBarManager.onEnterLicenseClicked = { [weak self] in
            self?.showLicenseWindowView()
        }
        menuBarManager.onRemoveLicenseClicked = { [weak self] in
            LicenseManager.shared.clearLicenseKey()
            Task { @MainActor [weak self] in
                self?.licenseStatus = await LicenseManager.shared.checkLicenseStatus()
                self?.menuBarManager.updateLicenseStatus(self?.licenseStatus ?? .trialActive(daysRemaining: 15))
            }
        }
        menuBarManager.onPreferencesClicked = { [weak self] in
            self?.openPreferences()
        }
        menuBarManager.onCheckForUpdatesClicked = { [weak self] in
            self?.updaterController.checkForUpdates(nil)
        }

        setupHotkeys()

        hotkeyManager.onHotkeyPressed = { [weak self] capturedApp in
            EventLogger.shared.log(.hotkeyPressed)

            // Block hotkey if license is expired or invalid
            guard let self = self else { return }
            if self.licenseStatus.isBlocked {
                debugLog("🚫 Hotkey blocked - license expired/invalid")
                self.showTrialExpiredPopup = true
                self.showTrialExpiredPopupWindow()
                return
            }

            // If overlay is visible in input mode, switch to all mode
            if self.overlayController.isVisible && self.overlayController.filterMode == .input {
                debugLog("🔍 Overlay visible in input mode, switching to all mode")
                self.overlayController.filterMode = .all
                self.overlayController.rescan()
            } else {
                self.showOverlay(targetApp: capturedApp)
            }
        }

        hotkeyManager.onRefreshPressed = { [weak self] in
            debugLog("🔄 Refresh hotkey pressed")
            self?.refreshAccessibilityScan()
        }

        hotkeyManager.onPreferencesPressed = { [weak self] in
            debugLog("⚙️ Preferences hotkey pressed (from CGEventTap)")
            self?.openPreferences()
        }

        hotkeyManager.shouldInterceptPreferences = { [weak self] in
            guard let self = self else { return false }
            // Only intercept Cmd+comma if Zaplr is active OR overlay is visible
            let isZaplrActive = NSApplication.shared.isActive
            let isOverlayVisible = self.overlayController.isVisible
            return isZaplrActive || isOverlayVisible
        }

        hotkeyManager.onInputFilterPressed = { [weak self] capturedApp in
            debugLog("🔍 Input filter hotkey pressed")

            // Block hotkey if license is expired or invalid
            guard let self = self else { return }
            if self.licenseStatus.isBlocked {
                debugLog("🚫 Input filter hotkey blocked - license expired/invalid")
                self.showTrialExpiredPopup = true
                self.showTrialExpiredPopupWindow()
                return
            }

            // If overlay is already visible, toggle filter mode
            if self.overlayController.isVisible {
                debugLog("🔍 Overlay visible, toggling filter mode")
                self.overlayController.toggleInputFilterMode()
            } else {
                // Show overlay in input filter mode
                debugLog("🔍 Showing overlay in input filter mode")
                self.overlayController.filterMode = .input
                self.showOverlay(targetApp: capturedApp)
            }
        }

        overlayController.onElementSelected = { [weak self] element, clickType, keepOpen in
            self?.clickElement(element, clickType: clickType, keepOpen: keepOpen)
        }

        overlayController.onPreferencesRequested = { [weak self] in
            self?.openPreferences()
        }

        // Setup keyboard router
        keyboardRouter.overlayController = overlayController

        // Connect click handler to overlay controller for overlap detection
        overlayController.clickHandler = clickHandler

        // PRE-WARM: Create overlay window immediately (hidden)
        overlayController.prewarmWindow()
        debugLog("✅ Overlay window pre-warmed")

        // Setup local event monitor for arrow keys and cmd+numbers
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            return self?.handleKeyEvent(event) ?? event
        }

        // Setup mouse event monitor - hide overlay on any mouse activity
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .swipe]) { [weak self] _ in
            guard let self = self else { return }
            if self.overlayController.isVisible {
                debugLog("🖱️ Mouse event detected - hiding overlay")
                self.overlayController.hide()
            }
        }

        // Setup app focus monitor - hide overlay when Zaplr loses focus
        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            // Always call hide() - it will handle the case where overlay is not visible
            debugLog("🔄 App lost focus - hiding overlay")
            self.overlayController.hide()
        }

        // Check license status on app launch
        Task { @MainActor [weak self] in
            self?.licenseStatus = await LicenseManager.shared.checkLicenseStatus()
            self?.menuBarManager.updateLicenseStatus(self?.licenseStatus ?? .trialActive(daysRemaining: 15))
            debugLog("📝 License status: \(self?.licenseStatus.displayMessage ?? "unknown")")
        }
    }

    private func showOverlay(targetApp: NSRunningApplication?) {
        // In test mode, log the action but also execute it (we want to test the real overlay)
        if TestingEnvironment.shared.isTestMode {
            ActionLogger.shared.log("show_overlay", context: ["targetApp": targetApp?.bundleIdentifier ?? "nil"])
        }


        // Debug: write to custom log file
        debugLog("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        debugLog("🚀 showOverlay() called")
        debugLog("   Provided targetApp: \(targetApp?.bundleIdentifier ?? "nil")")
        debugLog("   Frontmost app now: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "nil")")

        // If the captured app is Zaplr itself, use the stored currentTargetApp instead
        var actualTargetApp = targetApp
        if targetApp?.bundleIdentifier == "com.rbaumier.Zaplr" {
            actualTargetApp = self.overlayController.currentTargetApp
            debugLog("⚠️ Captured app is Zaplr itself, using stored target: \(actualTargetApp?.bundleIdentifier ?? "nil")")
        }

        if let bundleId = actualTargetApp?.bundleIdentifier, let pid = actualTargetApp?.processIdentifier {
            debugLog("🎯 Target app: \(bundleId) (PID: \(pid))")
        } else {
            debugLog("⚠️ No target app available!")
        }

        self.overlayController.show(targetApp: actualTargetApp)

    }

    private func clickElement(_ element: UIElement, clickType: ClickType, keepOpen: Bool) {
        let targetBeforeClick = overlayController.currentTargetApp

        // Log element selection
        let clickTypeString: String
        switch clickType {
        case .normal: clickTypeString = "normal"
        case .cmdClick: clickTypeString = "cmdClick"
        case .rightClick: clickTypeString = "rightClick"
        }
        EventLogger.shared.log(.elementSelected(title: element.title, clickType: clickTypeString, frame: element.frame))

        // Delegate to click handler
        clickHandler.clickElement(element, clickType: clickType, targetApp: targetBeforeClick)

        // Re-store the target app
        overlayController.currentTargetApp = targetBeforeClick

        // Close overlay unless keepOpen is true
        if !keepOpen {
            overlayController.hide()
        }
    }

    private func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
        return keyboardRouter.handleKeyEvent(event)
    }

    // MARK: - License Window Management

    private func showTrialExpiredPopupWindow() {
        let popup = TrialExpiredPopup {
            self.showTrialExpiredPopup = false
            self.showLicenseWindow = true
            self.showLicenseWindowView()
        }

        let hostingController = NSHostingController(rootView: popup)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Trial Expired"
        window.styleMask = [.titled, .closable]
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showLicenseWindowView() {
        let licenseView = LicenseWindow {
            Task { @MainActor [weak self] in
                self?.licenseStatus = await LicenseManager.shared.checkLicenseStatus()
                self?.menuBarManager.updateLicenseStatus(self?.licenseStatus ?? .trialActive(daysRemaining: 15))
                debugLog("📝 License updated: \(self?.licenseStatus.displayMessage ?? "unknown")")
            }
        }

        let hostingController = NSHostingController(rootView: licenseView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Enter License"
        window.styleMask = [.titled, .closable]
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Preferences Window Management

    @objc func openPreferences() {
        TestingEnvironment.shared.execute(actionName: "open_preferences") {
            debugLog("🔧 openPreferences() called")

            // Hide overlay if visible to prevent shortcut conflicts
            if self.overlayController.isVisible {
                debugLog("🔧 Hiding overlay before showing preferences")
                self.overlayController.hide()
            }

            // Use DispatchQueue.main.async to ensure we're on main thread
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }

                // If window already exists and is visible, bring it to front
                if let window = self.preferencesWindow, window.isVisible {
                    debugLog("🪟 Preferences window already exists, bringing to front")
                    window.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: true)
                    return
                }

                debugLog("🪟 Creating new preferences window")

                let contentView = PreferencesWindow(
                    onShortcutChanged: { [weak self] in
                        debugLog("🔄 Shortcut changed callback")
                        self?.reloadHotkeys()
                    },
                    onMenuBarVisibilityChanged: { [weak self] visible in
                        debugLog("🔄 Menu bar visibility changed: \(visible)")
                        self?.menuBarManager.setVisible(visible)
                    }
                )

                let window = NSWindow(
                    contentRect: NSRect(x: 0, y: 0, width: 500, height: 400),
                    styleMask: [.titled, .closable],
                    backing: .buffered,
                    defer: false
                )
                window.center()
                window.title = "Preferences"
                window.contentView = NSHostingView(rootView: contentView)
                window.isReleasedWhenClosed = false

                debugLog("🪟 Window created, showing...")
                window.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)

                self.preferencesWindow = window
                KeyboardEventManager.shared.setPreferencesOpen(true)

                // Observe window close to update KeyboardEventManager
                NotificationCenter.default.addObserver(
                    forName: NSWindow.willCloseNotification,
                    object: window,
                    queue: .main
                ) { _ in
                    TestingEnvironment.shared.execute(actionName: "close_preferences") {
                        KeyboardEventManager.shared.setPreferencesOpen(false)
                    }
                }

                debugLog("🪟 Preferences window shown")
            }
        }
    }

    private func setupHotkeys() {
        // Setup event handler ONCE
        if !hotkeyManager.setupEventHandler() {
            debugLog("❌ Event handler setup failed")
            return
        }

        // In test mode, use test hotkey: Cmd+Alt+Ctrl+Shift+F (keyCode 3)
        let finalTriggerKeyCode: UInt32?
        let finalTriggerModifiers: UInt32
        let finalRefreshKeyCode: UInt32
        let finalRefreshModifiers: UInt32

        if TestingEnvironment.shared.isTestMode {
            debugLog("🧪 Test mode detected - using test hotkey Cmd+Alt+Ctrl+Shift+F")
            finalTriggerKeyCode = 3  // F key
            finalTriggerModifiers = UInt32(cmdKey | optionKey | controlKey | shiftKey)
            finalRefreshKeyCode = 15  // R key
            finalRefreshModifiers = UInt32(cmdKey)
        } else {
            let triggerKeyCode = UInt32(UserDefaults.standard.integer(forKey: "triggerHotkeyKeyCode"))
            let triggerModifiers = UInt32(UserDefaults.standard.integer(forKey: "triggerHotkeyModifiers"))
            let refreshKeyCode = UInt32(UserDefaults.standard.integer(forKey: "refreshHotkeyKeyCode"))
            let refreshModifiers = UInt32(UserDefaults.standard.integer(forKey: "refreshHotkeyModifiers"))

            // Use defaults if not set (from HotkeyManager constants)
            // For trigger hotkey: auto-detect 'z' keyCode if not set (works for any layout)
            finalTriggerKeyCode = triggerKeyCode != 0 ? triggerKeyCode : nil
            finalTriggerModifiers = triggerModifiers != 0 ? triggerModifiers : HotkeyManager.defaultTriggerModifiers
            finalRefreshKeyCode = refreshKeyCode != 0 ? refreshKeyCode : HotkeyManager.defaultRefreshKeyCode
            finalRefreshModifiers = refreshModifiers != 0 ? refreshModifiers : HotkeyManager.defaultRefreshModifiers
        }

        if hotkeyManager.registerHotkey(keyCode: finalTriggerKeyCode, modifiers: finalTriggerModifiers) {
            debugLog("✅ Trigger hotkey registered")
        } else {
            debugLog("❌ Trigger hotkey registration failed")
        }

        if hotkeyManager.registerRefreshHotkey(keyCode: finalRefreshKeyCode, modifiers: finalRefreshModifiers) {
            debugLog("✅ Refresh hotkey registered")
        } else {
            debugLog("❌ Refresh hotkey registration failed")
        }

        // Option+I for input filter mode
        let inputFilterKeyCode = UInt32(UserDefaults.standard.integer(forKey: "inputFilterHotkeyKeyCode"))
        let inputFilterModifiers = UInt32(UserDefaults.standard.integer(forKey: "inputFilterHotkeyModifiers"))
        let finalInputFilterKeyCode = inputFilterKeyCode != 0 ? inputFilterKeyCode : HotkeyManager.defaultInputFilterKeyCode
        let finalInputFilterModifiers = inputFilterModifiers != 0 ? inputFilterModifiers : HotkeyManager.defaultInputFilterModifiers

        if hotkeyManager.registerInputFilterHotkey(keyCode: finalInputFilterKeyCode, modifiers: finalInputFilterModifiers) {
            debugLog("✅ Input filter hotkey registered")
        } else {
            debugLog("❌ Input filter hotkey registration failed")
        }

        // CMD+comma for preferences - use CGEventTap for system-wide interception
        if hotkeyManager.setupCmdCommaInterceptor() {
            debugLog("✅ CMD+comma interceptor installed (CGEventTap)")
        } else {
            debugLog("❌ CMD+comma interceptor installation failed")
        }
    }

    private func reloadHotkeys() {
        let triggerKeyCode = UInt32(UserDefaults.standard.integer(forKey: "triggerHotkeyKeyCode"))
        let triggerModifiers = UInt32(UserDefaults.standard.integer(forKey: "triggerHotkeyModifiers"))
        let refreshKeyCode = UInt32(UserDefaults.standard.integer(forKey: "refreshHotkeyKeyCode"))
        let refreshModifiers = UInt32(UserDefaults.standard.integer(forKey: "refreshHotkeyModifiers"))

        // Use defaults if not set (from HotkeyManager constants)
        let finalTriggerKeyCode = triggerKeyCode != 0 ? triggerKeyCode : HotkeyManager.defaultTriggerKeyCode
        let finalTriggerModifiers = triggerModifiers != 0 ? triggerModifiers : HotkeyManager.defaultTriggerModifiers
        let finalRefreshKeyCode = refreshKeyCode != 0 ? refreshKeyCode : HotkeyManager.defaultRefreshKeyCode
        let finalRefreshModifiers = refreshModifiers != 0 ? refreshModifiers : HotkeyManager.defaultRefreshModifiers

        _ = hotkeyManager.updateTriggerHotkey(keyCode: finalTriggerKeyCode, modifiers: finalTriggerModifiers)
        _ = hotkeyManager.updateRefreshHotkey(keyCode: finalRefreshKeyCode, modifiers: finalRefreshModifiers)

        debugLog("🔄 Hotkeys reloaded")
    }

    private func refreshAccessibilityScan() {
        // If overlay is currently visible, rescan it
        if overlayController.isVisible {
            debugLog("🔄 Rescanning overlay (overlay visible)")
            overlayController.rescan()
        } else {
            debugLog("ℹ️ Refresh hotkey pressed but overlay not visible (no action)")
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Cleanup test environment
        TestingEnvironment.shared.cleanup()
    }
}
