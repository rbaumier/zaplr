import AppKit
import Observation
import SwiftUI

/// The search panel: owns the overlay lifecycle, the extracted elements, the search results and the selection.
@MainActor @Observable
final class OverlayController {
    typealias Extract = @Sendable (NSRunningApplication) async -> Result<[UIElement], AccessibilityError>

    private(set) var searchQuery = ""
    private(set) var filterMode = FilterMode.all
    private(set) var error: AccessibilityError?
    private(set) var isVisible = false

    @ObservationIgnored private(set) var results: [UIElement] = []
    @ObservationIgnored private var selectedIndex = 0
    @ObservationIgnored private let highlights = HighlightOverlay()
    @ObservationIgnored private let extract: Extract
    /// The app this session targets; nil when hidden.
    @ObservationIgnored private var targetApp: NSRunningApplication?
    /// What a hotkey pressed while Zaplr is frontmost (e.g. from Settings) targets.
    @ObservationIgnored private var lastExternalApp = NSWorkspace.shared.frontmostApplication.flatMap { isExternal($0) ? $0 : nil }
    /// The extraction in flight; cancelling it drops its result.
    @ObservationIgnored private(set) var scan: Task<Void, Never>?
    /// Everything extracted from the target window on the overlay's screen, before the filter mode applies.
    @ObservationIgnored private var extracted: [UIElement] = []
    @ObservationIgnored private var elements: [UIElement] = []
    @ObservationIgnored private var searchIndex = Rust.SearchIndex([])
    @ObservationIgnored private lazy var panel = makePanel()
    /// AppKit-space point the panel centers on for this session, whatever its content's size.
    @ObservationIgnored private var panelCenter = CGPoint.zero

    private static let matchesMax = 50

    init(extract: @escaping Extract = { ElementExtractor.extract(from: $0) }) {
        self.extract = extract
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode, modifiers = event.modifierFlags
            let isConsumed = MainActor.assumeIsolated { self?.handleKeyDown(keyCode, modifiers) ?? false }
            return isConsumed ? nil : event
        }
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .swipe]) { [weak self] event in
            // Trailing momentum from a trackpad fling just before the hotkey is not the user leaving.
            guard event.type != .scrollWheel || event.momentumPhase.isEmpty else { return }
            MainActor.assumeIsolated { if self?.isVisible == true { self?.hide() } }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if self?.isVisible == true { self?.hide() } }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, Self.isExternal(app) else { return }
            MainActor.assumeIsolated { self?.lastExternalApp = app }
        }
        // The hosting view resizes the panel to its content (search row or error view), keeping the top-left corner.
        NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.placePanel() }
        }
    }

    // MARK: - Lifecycle

    func show(targetApp app: NSRunningApplication?, filterMode mode: FilterMode = .all) {
        filterMode = mode
        if isVisible {
            rescan()
            return
        }
        // The hotkey can fire while Zaplr is frontmost: target the app the user was in before.
        targetApp = [app, lastExternalApp].compactMap { $0 }.first(where: Self.isExternal)
        isVisible = true
        panelCenter = targetWindowCenter() ?? NSScreen.main.map { CGPoint(x: $0.visibleFrame.midX, y: $0.visibleFrame.midY) } ?? .zero
        placePanel()
        // Accessory apps need the forceful activation to take keyboard focus from the target app.
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        rescan()
    }

    func hide() {
        guard isVisible else { return }
        isVisible = false
        scan?.cancel()
        scan = nil
        panel.orderOut(nil)
        clearResults()
        targetApp?.activate()
        targetApp = nil
        filterMode = .all
        error = nil
    }

    /// Escape: leave keyboard focus on the selected element.
    func hideAndFocusSelected() {
        let selected = results.indices.contains(selectedIndex) ? results[selectedIndex] : nil
        hide()
        if let selected { ClickHandler.focus(selected) }
    }

    /// Drops the previous scan, then extracts the target window again.
    func rescan() {
        guard isVisible else { return }
        scan?.cancel()
        scan = nil
        clearResults()
        guard let app = targetApp, !app.isTerminated else {
            error = .noFocusedApp
            return
        }
        scan = Task { [extract] in
            let result = await extract(app)
            guard !Task.isCancelled else { return }
            scan = nil
            switch result {
            case .success(let found):
                error = nil
                extracted = onOverlayScreen(found)
                refreshResults()
            case .failure(let failure):
                error = failure
            }
        }
    }

    /// Re-filters what was extracted; a scan in flight applies the new mode when it lands.
    func setFilterMode(_ mode: FilterMode) {
        guard isVisible else { return }
        filterMode = mode
        refreshResults()
    }

    // MARK: - Search and selection

    func search(_ query: String) {
        searchQuery = query
        updateResults()
    }

    /// Drops the query, the extraction and everything derived from it.
    private func clearResults() {
        searchQuery = ""
        extracted = []
        elements = []
        searchIndex = Rust.SearchIndex([])
        results = []
        selectedIndex = 0
        highlights.hide()
    }

    private func refreshResults() {
        elements = extracted.filter { $0.isVisible(in: filterMode) }
        searchIndex = Rust.SearchIndex(elements)
        updateResults()
    }

    private func updateResults() {
        guard isVisible else { return }
        let matches = searchIndex.search(searchQuery).map { elements[$0] }
        // An empty query shows every element; only matches are capped.
        results = searchQuery.isEmpty ? matches : Array(matches.prefix(Self.matchesMax))
        highlights.show(results, on: panel.screen)
        select(0)
    }

    private func select(_ index: Int) {
        selectedIndex = index
        guard results.indices.contains(index) else { return }
        highlights.select(index)
        let frame = results[index].frame
        CGWarpMouseCursorPosition(CGPoint(x: frame.midX, y: frame.midY))
    }

    private func moveSelection(_ direction: NavigationDirection) {
        guard let next = Rust.neighbor(of: selectedIndex, in: results, direction: direction) else { return }
        select(next)
    }

    /// The highlight window covers the panel's screen only: elements elsewhere could be selected but not seen.
    private func onOverlayScreen(_ found: [UIElement]) -> [UIElement] {
        guard let screen = panel.screen, let primaryScreenHeight = NSScreen.screens.first?.frame.height else { return [] }
        let screenBounds = AX.flipped(screen.frame, primaryScreenHeight: primaryScreenHeight)
        return found.filter { $0.frame.intersects(screenBounds) }
    }

    private nonisolated static func isExternal(_ app: NSRunningApplication) -> Bool {
        app.processIdentifier != ProcessInfo.processInfo.processIdentifier && !app.isTerminated
    }

    private func click(_ element: UIElement, type: ClickType = .normal) {
        let bundleIdentifier = targetApp?.bundleIdentifier, allElements = extracted
        // The panel must be gone first, or a click under it lands in Zaplr.
        hide()
        if !ClickHandler.click(element, type: type, bundleIdentifier: bundleIdentifier, allElements: allElements) {
            NSSound.beep()
        }
    }

    // MARK: - Keyboard

    private enum Key {
        static let `return`: UInt16 = 36, delete: UInt16 = 51, escape: UInt16 = 53
        static let arrows: [UInt16: NavigationDirection] = [123: .left, 124: .right, 125: .down, 126: .up]
        /// ⌘1–⌘5: one per labelled shortcut (`HighlightLabels.shortcutCount`).
        static let digits: [UInt16: Int] = [18: 1, 19: 2, 20: 3, 21: 4, 23: 5]
    }

    /// Returns whether the key was consumed.
    private func handleKeyDown(_ keyCode: UInt16, _ flags: NSEvent.ModifierFlags) -> Bool {
        // Keys belong to whichever Zaplr window has focus (e.g. Settings) unless it is the search panel,
        // and to the input method while it composes (Return commits, arrows pick a candidate).
        guard isVisible, panel.isKeyWindow, (panel.firstResponder as? NSTextView)?.hasMarkedText() != true else { return false }
        if keyCode == Key.escape {
            hideAndFocusSelected()
            return true
        }
        let modifiers = flags.intersection([.command, .option, .shift, .control])

        if keyCode == Key.return {
            if results.indices.contains(selectedIndex) {
                let type: ClickType = modifiers.contains(.command) ? .cmdClick : modifiers.contains(.option) ? .rightClick : .normal
                click(results[selectedIndex], type: type)
            }
            return true
        }
        if keyCode == Key.delete, modifiers.isEmpty, searchQuery.isEmpty {
            if filterMode == .input { setFilterMode(.all) }
            return true
        }
        guard !results.isEmpty else { return false }
        if let direction = Key.arrows[keyCode] {
            moveSelection(direction)
            return true
        }
        if modifiers.contains(.command), let digit = Key.digits[keyCode] {
            if results.indices.contains(digit - 1) { click(results[digit - 1]) }
            return true
        }
        return false
    }

    // MARK: - Panel

    private func makePanel() -> NSPanel {
        let content = NSHostingView(rootView: OverlayContentView(controller: self))
        let panel = KeyablePanel(contentRect: CGRect(origin: .zero, size: content.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = content
        return panel
    }

    /// Centers the content-sized panel on `panelCenter`, kept on that point's screen.
    private func placePanel() {
        let visibleFrame = (NSScreen.screens.first { $0.frame.contains(panelCenter) } ?? NSScreen.main)?.visibleFrame
        panel.setFrame(Self.panelFrame(size: panel.frame.size, centeredOn: panelCenter, within: visibleFrame), display: true)
    }

    nonisolated static func panelFrame(size: CGSize, centeredOn center: CGPoint, within visibleFrame: CGRect?) -> CGRect {
        let centered = CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
        guard let visibleFrame else { return centered }
        return CGRect(x: min(max(centered.minX, visibleFrame.minX), visibleFrame.maxX - size.width),
                      y: min(max(centered.minY, visibleFrame.minY), visibleFrame.maxY - size.height),
                      width: size.width, height: size.height)
    }

    /// AppKit-space center of the target's focused window.
    /// Runs on the main thread before the panel shows: two AX IPCs (focused window, then its batched frame).
    private func targetWindowCenter() -> CGPoint? {
        guard let targetApp, let primaryScreenHeight = NSScreen.screens.first?.frame.height,
              let window = AX.element(AXUIElementCreateApplication(targetApp.processIdentifier), kAXFocusedWindowAttribute) else { return nil }
        let axFrame = AX.frame(window)
        guard axFrame.size != .zero else { return nil }
        let frame = AX.flipped(axFrame, primaryScreenHeight: primaryScreenHeight)
        return CGPoint(x: frame.midX, y: frame.midY)
    }
}

/// Borderless panels refuse key status by default; the search field needs it.
private final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
