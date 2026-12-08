import AppKit
import Observation
import SwiftUI

/// The search panel: owns the overlay lifecycle, the extracted elements, the search results and the selection.
@MainActor @Observable
final class OverlayController {
    var searchQuery = ""
    private(set) var results: [UIElement] = []
    private(set) var selectedIndex = 0
    private(set) var filterMode = FilterMode.all
    private(set) var error: AccessibilityError?
    private(set) var isVisible = false
    /// Shortcuts are left to the preferences window while it is open.
    @ObservationIgnored var isPreferencesOpen: () -> Bool = { false }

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
        // A hung target app would otherwise block each AX call for the ~6 s default.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.5)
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
            searchQuery = ""
            results = []
            rescan()
            return
        }
        // The hotkey can fire while Zaplr is frontmost: keep the app we were targeting.
        targetApp = app?.bundleIdentifier == Bundle.main.bundleIdentifier ? targetApp : app
        isVisible = true
        extracted = []
        searchQuery = ""
        results = []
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
        highlights.hide()
        targetApp?.activate()
        extracted = []
        elements = []
        results = []
        contextElement = nil
        searchQuery = ""
        filterMode = .all
        error = nil
    }

    /// Escape: leave keyboard focus on the selected element.
    func hideAndFocusSelected() {
        let selected = results.indices.contains(selectedIndex) ? results[selectedIndex] : nil
        let app = targetApp
        hide()
        if let selected { ClickHandler.focus(selected, targetApp: app) }
    }

    func rescan() {
        guard isVisible else { return }
        scan?.cancel()
        let app = targetApp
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

    private func refreshResults() {
        elements = extracted.filter { $0.isVisible(in: filterMode) }
        updateResults()
    }

    func updateResults() {
        guard isVisible else { return }
        let isContextual = searchQuery.contains(" ")
        let contextIndex = isContextual ? contextElement.flatMap { context in elements.firstIndex { $0.isSame(as: context) } } : nil
        // An empty query shows every element; only matches are capped.
        results = searchQuery.isEmpty ? elements : Array(Rust.search(searchQuery, in: elements, focusedIndex: contextIndex ?? 0).prefix(Self.matchesMax))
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
        guard let next = Rust.neighbor(of: selectedIndex, in: results.map(\.frame), direction: direction) else { return }
        select(next)
        rememberContext()
    }

    func activate(_ element: UIElement, _ type: ClickType = .normal) {
        let app = targetApp, allElements = extracted
        // The panel must be gone first, or a click under it lands in Zaplr.
        hide()
        ClickHandler.click(element, type: type, targetApp: app, allElements: allElements)
    }

    // MARK: - Keyboard

    private enum Key {
        static let `return`: UInt16 = 36, delete: UInt16 = 51, escape: UInt16 = 53
        static let arrows: [UInt16: NavigationDirection] = [123: .left, 124: .right, 125: .down, 126: .up]
        static let digits: [UInt16: Int] = [18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9]
    }

    /// Returns whether the key was consumed.
    private func handleKeyDown(_ keyCode: UInt16, _ flags: NSEvent.ModifierFlags) -> Bool {
        guard isVisible else { return false }
        if keyCode == Key.escape {
            hideAndFocusSelected()
            return true
        }
        guard !isPreferencesOpen() else { return false }
        let modifiers = flags.intersection([.command, .option, .shift, .control])

        switch keyCode {
        // Return and Delete belong to whichever window has focus unless it is the search panel.
        case let code where (code == Key.return || code == Key.delete) && !panel.isKeyWindow:
            return false
        case Key.return:
            if results.indices.contains(selectedIndex) {
                let type: ClickType = modifiers.contains(.command) ? .cmdClick : modifiers.contains(.option) ? .rightClick : .normal
                activate(results[selectedIndex], type)
            }
            return true
        case Key.delete where modifiers.isEmpty && searchQuery.isEmpty:
            if filterMode == .input { setFilterMode(.all) }
            return true
        case _ where results.isEmpty:
            return false
        case let code where Key.arrows[code] != nil:
            moveSelection(Key.arrows[code]!)
            return true
        case let code where modifiers.contains(.command) && Key.digits[code] != nil:
            let index = Key.digits[code]! - 1
            // Only the labelled shortcuts are live.
            guard index < HighlightLabels.shortcutCount else { return false }
            if results.indices.contains(index) { activate(results[index]) }
            return true
        default:
            return false
        }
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
        let size = CGSize(width: 200, height: 500)
        let reference = targetWindowFrame() ?? NSScreen.main?.visibleFrame ?? .zero
        return CGRect(x: reference.midX - size.width / 2, y: reference.midY - size.height / 2, width: size.width, height: size.height)
    }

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
