import SwiftUI
import Carbon
import Sparkle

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

    // Retained windows to prevent deallocation
    var preferencesWindow: NSWindow?
    private var trialWindow: NSWindow?
    private var licenseWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupTestEnvironment()
        EventLogger.shared.log(.appLaunched)
        setupMenuBar()
        setupHotkeys()
        setupHotkeyCallbacks()
        setupOverlayController()
        setupEventMonitors()
        checkLicenseOnLaunch()
    }

    // MARK: - Launch Setup

    private func setupTestEnvironment() {
        let testEnv = TestingEnvironment.shared
        if testEnv.isTestMode {
            debugLog("Test mode detected - actions will be logged")
        }
    }

    private func setupMenuBar() {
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
    }

    private func setupHotkeyCallbacks() {
        hotkeyManager.onHotkeyPressed = { [weak self] capturedApp in
            EventLogger.shared.log(.hotkeyPressed)

            guard let self = self else { return }
            if self.licenseStatus.isBlocked {
                self.showTrialExpiredPopup = true
                self.showTrialExpiredPopupWindow()
                return
            }

            if self.overlayController.isVisible && self.overlayController.filterMode == .input {
                self.overlayController.filterMode = .all
                self.overlayController.rescan()
            } else {
                self.showOverlay(targetApp: capturedApp)
            }
        }

        hotkeyManager.onRefreshPressed = { [weak self] in
            self?.refreshAccessibilityScan()
        }

        hotkeyManager.onPreferencesPressed = { [weak self] in
            self?.openPreferences()
        }

        hotkeyManager.shouldInterceptPreferences = { [weak self] in
            guard let self = self else { return false }
            let isZaplrActive = NSApplication.shared.isActive
            let isOverlayVisible = self.overlayController.isVisible
            return isZaplrActive || isOverlayVisible
        }

        hotkeyManager.onInputFilterPressed = { [weak self] capturedApp in
            guard let self = self else { return }
            if self.licenseStatus.isBlocked {
                self.showTrialExpiredPopup = true
                self.showTrialExpiredPopupWindow()
                return
            }

            if self.overlayController.isVisible {
                self.overlayController.toggleInputFilterMode()
            } else {
                self.overlayController.filterMode = .input
                self.showOverlay(targetApp: capturedApp)
            }
        }
    }

    private func setupOverlayController() {
        overlayController.onElementSelected = { [weak self] element, clickType, keepOpen in
            self?.clickElement(element, clickType: clickType, keepOpen: keepOpen)
        }

        overlayController.onPreferencesRequested = { [weak self] in
            self?.openPreferences()
        }

        keyboardRouter.overlayController = overlayController
        overlayController.clickHandler = clickHandler

        overlayController.prewarmWindow()
    }

    private func setupEventMonitors() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            return self?.handleKeyEvent(event) ?? event
        }

        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .swipe]) { [weak self] _ in
            guard let self = self else { return }
            if self.overlayController.isVisible {
                self.overlayController.hide()
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            self.overlayController.hide()
        }
    }

    private func checkLicenseOnLaunch() {
        Task { @MainActor [weak self] in
            self?.licenseStatus = await LicenseManager.shared.checkLicenseStatus()
            self?.menuBarManager.updateLicenseStatus(self?.licenseStatus ?? .trialActive(daysRemaining: 15))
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

    // MARK: - Window Management

    private func showHostedWindow<Content: View>(
        title: String,
        styleMask: NSWindow.StyleMask,
        content: Content
    ) -> NSWindow {
        let hostingController = NSHostingController(rootView: content)
        let window = NSWindow(contentViewController: hostingController)
        window.title = title
        window.styleMask = styleMask
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        return window
    }

    private func showTrialExpiredPopupWindow() {
        // Reuse existing window if visible
        if let existing = trialWindow, existing.isVisible {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let popup = TrialExpiredPopup {
            self.showTrialExpiredPopup = false
            self.showLicenseWindow = true
            self.showLicenseWindowView()
        }

        self.trialWindow = showHostedWindow(
            title: "Trial Expired",
            styleMask: [.titled, .closable],
            content: popup
        )
    }

    private func showLicenseWindowView() {
        // Reuse existing window if visible
        if let existing = licenseWindow, existing.isVisible {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let licenseView = LicenseWindow { [weak self] in
            // Close trial expired popup if open
            self?.trialWindow?.close()
            self?.showTrialExpiredPopup = false

            Task { @MainActor [weak self] in
                self?.licenseStatus = await LicenseManager.shared.checkLicenseStatus()
                self?.menuBarManager.updateLicenseStatus(self?.licenseStatus ?? .trialActive(daysRemaining: 15))
            }
        }

        self.licenseWindow = showHostedWindow(
            title: "Enter License",
            styleMask: [.titled, .closable],
            content: licenseView
        )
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
                    NSApp.activate()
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
                window.title = "Settings"
                window.contentView = NSHostingView(rootView: contentView)
                window.isReleasedWhenClosed = false

                debugLog("🪟 Window created, showing...")
                window.makeKeyAndOrderFront(nil)
                NSApp.activate()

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
