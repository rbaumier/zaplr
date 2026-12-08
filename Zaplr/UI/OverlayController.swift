import AppKit
import Observation
import SwiftUI

/// The search panel: owns the overlay lifecycle, the extracted elements, the search results and the selection.
@MainActor @Observable
final class OverlayController {
    private(set) var searchQuery = ""
    private(set) var filterMode = FilterMode.all
    private(set) var error: AccessibilityError?
    private(set) var isVisible = false

    @ObservationIgnored private var results: [UIElement] = []
    @ObservationIgnored private var selectedIndex = 0
    @ObservationIgnored private let highlights = HighlightOverlay()
    @ObservationIgnored private var targetApp: NSRunningApplication?
    /// The extraction in flight; a result from any other scan is stale and dropped.
    @ObservationIgnored private var scan: Task<Result<[UIElement], AccessibilityError>, Never>?
    /// Everything extracted from the target window, before the filter mode applies.
    @ObservationIgnored private var extracted: [UIElement] = []
    @ObservationIgnored private var elements: [UIElement] = []
    /// Element a query with a space searches around (contextual search).
    @ObservationIgnored private var contextElement: UIElement?
    @ObservationIgnored private lazy var panel = makePanel()

    private static let matchesMax = 50

    init() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode, modifiers = event.modifierFlags
            let isConsumed = MainActor.assumeIsolated { self?.handleKeyDown(keyCode, modifiers) ?? false }
            return isConsumed ? nil : event
        }
        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .swipe]) { [weak self] _ in
            MainActor.assumeIsolated { if self?.isVisible == true { self?.hide() } }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if self?.isVisible == true { self?.hide() } }
        }
        _ = panel
    }

    // MARK: - Lifecycle

    func show(targetApp app: NSRunningApplication?, filterMode mode: FilterMode = .all) {
        filterMode = mode
        if isVisible {
            clearResults()
            rescan()
            return
        }
        // The hotkey can fire while Zaplr is frontmost: keep the app we were targeting.
        targetApp = app?.bundleIdentifier == Bundle.main.bundleIdentifier ? targetApp : app
        isVisible = true
        extracted = []
        clearResults()
        panel.setFrame(panelFrame(), display: true)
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
        extracted = []
        elements = []
        filterMode = .all
        error = nil
    }

    /// Escape: leave keyboard focus on the selected element.
    func hideAndFocusSelected() {
        let selected = results.indices.contains(selectedIndex) ? results[selectedIndex] : nil
        hide()
        if let selected { ClickHandler.focus(selected) }
    }

    func rescan() {
        guard isVisible else { return }
        scan?.cancel()
        guard let app = targetApp else {
            scan = nil
            error = .noFocusedApp
            return
        }
        let current = Task.detached(priority: .userInitiated) { ElementExtractor.extract(from: app) }
        scan = current
        Task {
            let result = await current.value
            guard scan == current else { return }
            scan = nil
            switch result {
            case .success(let found):
                error = nil
                extracted = found
                refreshResults()
            case .failure(let failure):
                error = failure
                clearResults()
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

    /// Drops the query, the results and their boxes from a previous scan.
    private func clearResults() {
        searchQuery = ""
        results = []
        selectedIndex = 0
        contextElement = nil
        highlights.hide()
    }

    private func refreshResults() {
        elements = extracted.filter { $0.isVisible(in: filterMode) }
        updateResults()
    }

    private func updateResults() {
        guard isVisible else { return }
        let isContextual = searchQuery.contains(" ")
        let contextIndex = isContextual ? contextElement.flatMap { context in elements.firstIndex { $0.isSame(as: context) } } : nil
        let matches = Rust.search(searchQuery, in: elements, focusedIndex: contextIndex).map { elements[$0] }
        // An empty query shows every element; only matches are capped.
        results = searchQuery.isEmpty ? matches : Array(matches.prefix(Self.matchesMax))
        highlights.show(results, on: panel.screen)
        select(0)
        if !isContextual { rememberContext() }
    }

    private func select(_ index: Int) {
        selectedIndex = index
        guard results.indices.contains(index) else { return }
        highlights.select(index)
        let frame = results[index].frame
        CGWarpMouseCursorPosition(CGPoint(x: frame.midX, y: frame.midY))
    }

    private func rememberContext() {
        guard results.indices.contains(selectedIndex) else { return }
        contextElement = results[selectedIndex]
    }

    private func moveSelection(_ direction: NavigationDirection) {
        guard let next = Rust.neighbor(of: selectedIndex, in: results, direction: direction) else { return }
        select(next)
        rememberContext()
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
        guard isVisible else { return false }
        if keyCode == Key.escape {
            hideAndFocusSelected()
            return true
        }
        // Other keys belong to whichever Zaplr window has focus (e.g. Settings) unless it is the search panel.
        guard panel.isKeyWindow else { return false }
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
        let panel = KeyablePanel(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        panel.level = .floating
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: OverlayContentView(controller: self))
        return panel
    }

    /// Centered on the target's focused window, else on the main screen.
    private func panelFrame() -> CGRect {
        let size = OverlayContentView.panelSize
        let reference = targetWindowFrame() ?? NSScreen.main?.visibleFrame ?? .zero
        return CGRect(x: reference.midX - size.width / 2, y: reference.midY - size.height / 2, width: size.width, height: size.height)
    }

    /// Runs on the main thread before the panel shows: two AX IPCs (focused window, then its batched frame).
    private func targetWindowFrame() -> CGRect? {
        guard let targetApp, let primaryScreenHeight = NSScreen.screens.first?.frame.height,
              let window = AX.element(AXUIElementCreateApplication(targetApp.processIdentifier), kAXFocusedWindowAttribute) else { return nil }
        let axFrame = AX.frame(window)
        guard axFrame.size != .zero else { return nil }
        return AX.flipped(axFrame, primaryScreenHeight: primaryScreenHeight)
    }
}

/// Borderless panels refuse key status by default; the search field needs it.
private final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
