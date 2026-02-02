import SwiftUI
import AppKit

/// Manages the overlay window lifecycle: creation, positioning, show/hide
class OverlayWindowManager {
    private(set) var window: SearchInputWindow?
    private var hostingView: NSHostingView<MainContentView>?
    private var clickOutsideMonitor: Any?

    deinit {
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }
    }

    // MARK: - Window Creation

    func createWindow(controller: SearchInputWindowController) {
        window = SearchInputWindow()
        let mainView = MainContentView(controller: controller)
        hostingView = NSHostingView(rootView: mainView)
        window?.contentView = hostingView
    }

    // MARK: - Window Positioning

    func centerWindow(targetApp: NSRunningApplication?) {
        guard let window = window else { return }

        let overlayWidth: CGFloat = Constants.overlayWidth
        let overlayHeight: CGFloat = Constants.overlayHeight

        // Try to get the focused window frame from the target app
        let targetFrame = resolveTargetFrame(targetApp: targetApp)

        // Find the screen that contains the target window
        let targetScreen = findTargetScreen(for: targetFrame)

        guard let screen = targetScreen ?? NSScreen.main ?? NSScreen.screens.first else {
            return
        }

        let referenceFrame = targetFrame ?? screen.visibleFrame
        let x = referenceFrame.midX - overlayWidth / 2
        let y = referenceFrame.midY - overlayHeight / 2

        window.setFrame(NSRect(x: x, y: y, width: overlayWidth, height: overlayHeight), display: true)
    }

    // MARK: - Show / Hide

    func showAndActivate() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func hide() {
        window?.setAccessibilityValue("false")
        window?.orderOut(nil)
        removeClickOutsideMonitor()
    }

    func setAccessibilityShown() {
        window?.setAccessibilityValue("true")
    }

    // MARK: - Click Outside Monitor

    func installClickOutsideMonitor(onClickOutside: @escaping () -> Void) {
        removeClickOutsideMonitor()

        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self = self, let window = self.window else { return }

            let clickLocation = NSEvent.mouseLocation
            let windowFrame = window.frame

            if !windowFrame.contains(clickLocation) {
                onClickOutside()
            }
        }
    }

    func removeClickOutsideMonitor() {
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }
    }

    // MARK: - Private Helpers

    private func resolveTargetFrame(targetApp: NSRunningApplication?) -> CGRect? {
        guard let targetApp = targetApp, let pid = targetApp.processIdentifier as pid_t? else {
            return nil
        }

        let app = AXUIElementCreateApplication(pid)
        var focusedWindow: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focusedWindow)

        guard result == .success,
              let window = focusedWindow,
              let windowElement = AXSafeCast.toAXElement(window) else {
            return nil
        }

        var positionValue: CFTypeRef?
        var sizeValue: CFTypeRef?

        guard AXUIElementCopyAttributeValue(windowElement, kAXPositionAttribute as CFString, &positionValue) == .success,
              AXUIElementCopyAttributeValue(windowElement, kAXSizeAttribute as CFString, &sizeValue) == .success,
              let position = AXSafeCast.toCGPoint(positionValue),
              let size = AXSafeCast.toCGSize(sizeValue) else {
            return nil
        }

        let screenHeight = CoordinateConverter.getScreenHeight()
        guard screenHeight > 0 else { return nil }

        let screenPosition = CoordinateConverter.axToScreen(
            axPosition: position,
            size: size,
            screenHeight: screenHeight
        )

        return CGRect(origin: screenPosition, size: size)
    }

    private func findTargetScreen(for targetFrame: CGRect?) -> NSScreen? {
        guard let targetFrame = targetFrame else { return nil }

        var maxIntersection: CGFloat = 0
        var targetScreen: NSScreen?

        for screen in NSScreen.screens {
            let intersection = screen.frame.intersection(targetFrame)
            let area = intersection.width * intersection.height

            if area > maxIntersection {
                maxIntersection = area
                targetScreen = screen
            }
        }

        return targetScreen
    }
}
