import SwiftUI
import Carbon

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
class Logger {
    // Singleton instance
    static let shared = Logger()

    // Log file path (from Constants)
    private let logPath = Constants.debugLogPath

    // Queue for thread-safe file operations
    private let queue = DispatchQueue(label: "com.zaplr.logger", qos: .utility)

    // Date formatter (reused for performance)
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
        queue.async { [weak self] in
            guard let self = self else { return }

            let timestamp = self.dateFormatter.string(from: Date())
            let logMessage = "[\(timestamp)] \(message)\n"

            guard let data = logMessage.data(using: .utf8) else { return }

            if FileManager.default.fileExists(atPath: self.logPath) {
                // Append to existing file
                if let fileHandle = FileHandle(forWritingAtPath: self.logPath) {
                    fileHandle.seekToEndOfFile()
                    fileHandle.write(data)
                    fileHandle.closeFile()
                }
            } else {
                // Create new file
                try? data.write(to: URL(fileURLWithPath: self.logPath))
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

class AppDelegate: NSObject, NSApplicationDelegate {
    let menuBarManager = MenuBarManager()
    let hotkeyManager = HotkeyManager()
    let overlayController = OverlayWindowController()

    // License state
    var licenseStatus: LicenseStatus = .trialActive(daysRemaining: 15)
    var showLicenseWindow = false
    var showTrialExpiredPopup = false

    // Preferences window
    var preferencesWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Set to .regular to allow reliable keyboard focus
        // LSUIElement in Info.plist prevents Dock icon
        NSApp.setActivationPolicy(.regular)

        // Initialize test environment (detects -isTesting argument)
        let testEnv = TestingEnvironment.shared
        if testEnv.isTestMode {
            debugLog("🧪 Test mode detected - actions will be logged")
        }

        // Log app launch for testing
        EventLogger.shared.log(.appLaunched)

        // Test Rust bridge connection
        let rustExtractor = RustExtractor()
        if rustExtractor.testConnection() {
            debugLog("✅ Rust extraction engine initialized")
        } else {
            debugLog("❌ Rust extraction engine connection failed")
        }

        menuBarManager.setup()
        menuBarManager.onQuitClicked = {
            NSApp.terminate(nil)
        }
        menuBarManager.onEnterLicenseClicked = { [weak self] in
            self?.showLicenseWindowView()
        }
        menuBarManager.onRemoveLicenseClicked = { [weak self] in
            LicenseManager.shared.clearLicenseKey()
            Task { [weak self] in
                self?.licenseStatus = await LicenseManager.shared.checkLicenseStatus()
                self?.menuBarManager.updateLicenseStatus(self?.licenseStatus ?? .trialActive(daysRemaining: 15))
            }
        }
        menuBarManager.onPreferencesClicked = { [weak self] in
            self?.openPreferences()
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

            self.showOverlay(targetApp: capturedApp)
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

        overlayController.onElementSelected = { [weak self] element, clickType, keepOpen in
            self?.clickElement(element, clickType: clickType, keepOpen: keepOpen)
        }

        overlayController.onPreferencesRequested = { [weak self] in
            self?.openPreferences()
        }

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
        Task { [weak self] in
            self?.licenseStatus = await LicenseManager.shared.checkLicenseStatus()
            self?.menuBarManager.updateLicenseStatus(self?.licenseStatus ?? .trialActive(daysRemaining: 15))
            debugLog("📝 License status: \(self?.licenseStatus.displayMessage ?? "unknown")")
        }
    }

    private func showOverlay(targetApp: NSRunningApplication?) {
        TestingEnvironment.shared.execute(
            actionName: "show_overlay",
            context: ["targetApp": targetApp?.bundleIdentifier ?? "nil"]
        ) {
            PerformanceProfiler.shared.start("3_showOverlay_total")

            // Debug: write to custom log file
            debugLog("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            debugLog("🚀 showOverlay() called")
            debugLog("   Provided targetApp: \(targetApp?.bundleIdentifier ?? "nil")")
            debugLog("   Frontmost app now: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "nil")")

            PerformanceProfiler.shared.start("3a_target_resolution")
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
            PerformanceProfiler.shared.end("3a_target_resolution")

            PerformanceProfiler.shared.start("3b_overlay_show_call")
            self.overlayController.show(targetApp: actualTargetApp)
            PerformanceProfiler.shared.end("3b_overlay_show_call")

            PerformanceProfiler.shared.end("3_showOverlay_total")
        }
    }

    private func clickElement(_ element: UIElement, clickType: ClickType, keepOpen: Bool) {
        debugLog("🖱️ clickElement() called")
        debugLog("   Element: '\(element.title)' role: \(element.role)")
        debugLog("   clickType: \(clickType)")
        debugLog("   keepOpen: \(keepOpen)")

        // Log element selection
        let clickTypeString: String
        switch clickType {
        case .normal: clickTypeString = "normal"
        case .cmdClick: clickTypeString = "cmdClick"
        case .rightClick: clickTypeString = "rightClick"
        }
        EventLogger.shared.log(.elementSelected(title: element.title, clickType: clickTypeString, frame: element.frame))

        // Capture current target app BEFORE clicking
        let targetBeforeClick = overlayController.currentTargetApp
        debugLog("   Target before click: \(targetBeforeClick?.bundleIdentifier ?? "nil")")

        // Activate target app FIRST so it receives the click
        if let targetApp = targetBeforeClick {
            targetApp.activate(options: .activateIgnoringOtherApps)
            debugLog("   ✅ Activated target app: \(targetApp.bundleIdentifier ?? "unknown")")
        }

        // Use stored frame for click position (works for both Finder and Rust elements)
        let clickPoint = CGPoint(
            x: element.frame.origin.x + element.frame.width / 2,
            y: element.frame.origin.y + element.frame.height / 2
        )
        debugLog("   Clicking at center: \(clickPoint)")

        // Always use mouse simulation for consistent behavior
        // AXPress doesn't work reliably for web links and toggle buttons
        debugLog("   Using mouse simulation for consistent click behavior")

        // Use mouse click simulation (works for all cases)
        switch clickType {
        case .normal:
            // Only Finder needs double-click for files/folders
            let isFinder = targetBeforeClick?.bundleIdentifier == Constants.finderBundleID
            let needsDoubleClick = isFinder

            if needsDoubleClick {
                debugLog("   Simulating double-click for Finder")

                // Simulate double-click (Finder needs double-click for files/folders)
                let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: clickPoint, mouseButton: .left)
                event?.setIntegerValueField(.mouseEventClickState, value: 1)
                event?.flags = .init() // Clear any modifier flags

                // First click
                event?.post(tap: .cghidEventTap)
                event?.type = .leftMouseUp
                event?.post(tap: .cghidEventTap)

                // Second click
                event?.setIntegerValueField(.mouseEventClickState, value: 2)
                event?.type = .leftMouseDown
                event?.post(tap: .cghidEventTap)
                event?.type = .leftMouseUp
                event?.post(tap: .cghidEventTap)

                debugLog("   Double-click sent")
            } else {
                debugLog("   Simulating single-click")

                // Simulate single-click (for browsers, apps, web links, etc.)
                let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: clickPoint, mouseButton: .left)
                event?.setIntegerValueField(.mouseEventClickState, value: 1)
                event?.flags = .init() // Clear any modifier flags

                // Single click
                event?.post(tap: .cghidEventTap)
                event?.type = .leftMouseUp
                event?.post(tap: .cghidEventTap)

                debugLog("   Single-click sent")
            }

        case .cmdClick:
            debugLog("   Simulating Cmd+click")

            // Simulate Cmd+click (open in new tab/window)
            let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: clickPoint, mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .maskCommand // Set Cmd modifier flag

            // Click down
            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            debugLog("   Cmd+click sent")

        case .rightClick:
            debugLog("   Simulating right-click")

            // Simulate right-click (context menu)
            let event = CGEvent(mouseEventSource: nil, mouseType: .rightMouseDown, mouseCursorPosition: clickPoint, mouseButton: .right)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .init() // Clear any modifier flags

            // Right click down
            event?.post(tap: .cghidEventTap)
            event?.type = .rightMouseUp
            event?.post(tap: .cghidEventTap)

            debugLog("   Right-click sent")
        }

        // Re-store the target app
        self.overlayController.currentTargetApp = targetBeforeClick
        debugLog("   Target restored after click: \(self.overlayController.currentTargetApp?.bundleIdentifier ?? "nil")")

        // Close overlay unless keepOpen is true
        if !keepOpen {
            self.overlayController.hide()
        }
    }

    private func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
        // Escape key - always close overlay if window is visible
        // (Special case: works even if preferences are open)
        if event.keyCode == 53 {
            if overlayController.isVisible {
                if TestingEnvironment.shared.isTestMode {
                    ActionLogger.shared.log("key_pressed", context: ["key": "escape"])
                }
                overlayController.hide()
                return nil
            }
            return event
        }

        // Use centralized decision logic for all other shortcuts
        guard KeyboardEventManager.shared.shouldInterceptShortcuts(context: "ZaplrApp") else {
            return event
        }

        // Cmd+Alt+Ctrl+Shift+R - rescan (only when overlay visible)
        if event.keyCode == 15 && // R key
           event.modifierFlags.contains(.command) &&
           event.modifierFlags.contains(.option) &&
           event.modifierFlags.contains(.control) &&
           event.modifierFlags.contains(.shift) {
            debugLog("🔄 Rescan hotkey pressed (Cmd+Alt+Ctrl+Shift+R)")
            overlayController.rescan()
            return nil
        }

        // Only handle other keys if overlay has results
        guard overlayController.results.count > 0 else { return event }

        // Arrow keys - spatial navigation
        if event.keyCode == 125 { // Down arrow
            if TestingEnvironment.shared.isTestMode {
                ActionLogger.shared.log("key_pressed", context: ["key": "arrow_down"])
            }
            let fromIndex = overlayController.selectedIndex
            overlayController.moveSelectionSpatial(direction: .down)
            let toIndex = overlayController.selectedIndex
            if fromIndex != toIndex {
                EventLogger.shared.log(.spatialNavigation(direction: "down", fromIndex: fromIndex, toIndex: toIndex))
                if TestingEnvironment.shared.isTestMode && toIndex < overlayController.results.count {
                    let selectedElement = overlayController.results[toIndex].element
                    ActionLogger.shared.log("element_selected", context: [
                        "index": String(toIndex),
                        "text": selectedElement.title ?? "no-title"
                    ])
                }
            }
            return nil
        } else if event.keyCode == 126 { // Up arrow
            if TestingEnvironment.shared.isTestMode {
                ActionLogger.shared.log("key_pressed", context: ["key": "arrow_up"])
            }
            let fromIndex = overlayController.selectedIndex
            overlayController.moveSelectionSpatial(direction: .up)
            let toIndex = overlayController.selectedIndex
            if fromIndex != toIndex {
                EventLogger.shared.log(.spatialNavigation(direction: "up", fromIndex: fromIndex, toIndex: toIndex))
                if TestingEnvironment.shared.isTestMode && toIndex < overlayController.results.count {
                    let selectedElement = overlayController.results[toIndex].element
                    ActionLogger.shared.log("element_selected", context: [
                        "index": String(toIndex),
                        "text": selectedElement.title ?? "no-title"
                    ])
                }
            }
            return nil
        } else if event.keyCode == 123 { // Left arrow
            let fromIndex = overlayController.selectedIndex
            overlayController.moveSelectionSpatial(direction: .left)
            let toIndex = overlayController.selectedIndex
            if fromIndex != toIndex {
                EventLogger.shared.log(.spatialNavigation(direction: "left", fromIndex: fromIndex, toIndex: toIndex))
            }
            return nil
        } else if event.keyCode == 124 { // Right arrow
            let fromIndex = overlayController.selectedIndex
            overlayController.moveSelectionSpatial(direction: .right)
            let toIndex = overlayController.selectedIndex
            if fromIndex != toIndex {
                EventLogger.shared.log(.spatialNavigation(direction: "right", fromIndex: fromIndex, toIndex: toIndex))
            }
            return nil
        }

        // Note: Return key (with/without modifiers) is now handled by FocusableTextField
        // in SearchView.swift via the onSubmitWithModifiers callback

        // Cmd+1 through Cmd+9 shortcuts for quick selection
        if event.modifierFlags.contains(.command) {
            debugLog("🔑 ZaplrApp: Cmd shortcut keyCode=\(event.keyCode)")

            // Only handle Cmd+1 through Cmd+9 (number keys)
            let numberKeyMap: [UInt16: Int] = [
                18: 0, 19: 1, 20: 2, 21: 3, 23: 4,
                22: 5, 26: 6, 28: 7, 25: 8
            ]

            if let numberIndex = numberKeyMap[event.keyCode] {
                // Apply context-aware shortcut start index
                let targetIndex = overlayController.shortcutStartIndex + numberIndex

                debugLog("🔢 Number shortcut: cmd+\(numberIndex + 1) → index \(targetIndex) (start: \(overlayController.shortcutStartIndex))")

                guard targetIndex < overlayController.results.count else {
                    debugLog("   ⚠️ Index out of bounds (\(targetIndex) >= \(overlayController.results.count))")
                    return nil
                }

                let result = overlayController.results[targetIndex]
                let keepOpen = event.modifierFlags.contains(.shift)
                overlayController.onElementSelected?(result.element, .normal, keepOpen)
                return nil
            }

            // All other CMD shortcuts: let SearchView handle them
            return event
        }

        return event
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
            Task { [weak self] in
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

        let triggerKeyCode = UInt32(UserDefaults.standard.integer(forKey: "triggerHotkeyKeyCode"))
        let triggerModifiers = UInt32(UserDefaults.standard.integer(forKey: "triggerHotkeyModifiers"))
        let refreshKeyCode = UInt32(UserDefaults.standard.integer(forKey: "refreshHotkeyKeyCode"))
        let refreshModifiers = UInt32(UserDefaults.standard.integer(forKey: "refreshHotkeyModifiers"))

        // Use defaults if not set (from HotkeyManager constants)
        // For trigger hotkey: auto-detect 'z' keyCode if not set (works for any layout)
        let finalTriggerKeyCode: UInt32? = triggerKeyCode != 0 ? triggerKeyCode : nil
        let finalTriggerModifiers = triggerModifiers != 0 ? triggerModifiers : HotkeyManager.defaultTriggerModifiers
        let finalRefreshKeyCode = refreshKeyCode != 0 ? refreshKeyCode : HotkeyManager.defaultRefreshKeyCode
        let finalRefreshModifiers = refreshModifiers != 0 ? refreshModifiers : HotkeyManager.defaultRefreshModifiers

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
