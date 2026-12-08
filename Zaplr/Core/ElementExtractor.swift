import AppKit
import ApplicationServices

enum AccessibilityError: Error, Equatable {
    case permissionDenied
    case noFocusedApp

    var title: String {
        switch self {
        case .permissionDenied: "Accessibility Permission Required"
        case .noFocusedApp: "No Application Focused"
        }
    }

    var message: String {
        switch self {
        case .permissionDenied: "Accessibility permission denied. Please grant Zaplr permission in System Settings > Privacy & Security > Accessibility."
        case .noFocusedApp: "No focused application detected. Please activate an application window and try again."
        }
    }
}

/// Walks the focused window of an app and returns the elements the user can target.
/// Results are cached 5 s per window (and per URL for browsers); app switches clear the cache.
/// Thread-safe: the cache is behind a lock, everything else is immutable.
final class ElementExtractor: @unchecked Sendable {
    private struct CacheEntry {
        let elements: [UIElement]
        let date: Date
    }

    private static let cacheTTL: TimeInterval = 5
    private static let maxDepth = 20
    private static let timeout: TimeInterval = 5
    private static let prunedRoles: Set<String> = ["AXMenuBar", "AXMenu", "AXMenuItem", "AXMenuBarItem", "AXScrollBar", "AXSplitter", "AXToolbar"]
    private static let clickableRoles: Set<String> = [
        "AXButton", "AXLink", "AXMenuItem", "AXPopUpButton", "AXCheckBox", "AXRadioButton", "AXTextField",
        "AXTextArea", "AXComboBox", "AXSearchField", "AXRow", "AXTab", "AXRadioGroup", "AXCell",
    ]
    private static let batchedAttributes = [
        kAXRoleAttribute, kAXChildrenAttribute, kAXTitleAttribute, kAXValueAttribute,
        kAXPositionAttribute, kAXSizeAttribute, kAXHiddenAttribute,
    ]

    private let lock = NSLock()
    private var cache: [String: CacheEntry] = [:]
    private var appActivationObserver: NSObjectProtocol?

    init() {
        appActivationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.invalidateCache() }
    }

    deinit {
        appActivationObserver.map(NSWorkspace.shared.notificationCenter.removeObserver)
    }

    func invalidateCache() {
        lock.withLock { cache.removeAll() }
    }

    func extract(from targetApp: NSRunningApplication?) -> Result<[UIElement], AccessibilityError> {
        guard AXIsProcessTrusted() else { return .failure(.permissionDenied) }
        guard let app = targetApp ?? NSWorkspace.shared.frontmostApplication else { return .failure(.noFocusedApp) }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        let bundleID = app.bundleIdentifier
        let focusedWindow = AX.element(appElement, kAXFocusedWindowAttribute)
        let url = Browsers.contains(bundleID) ? Browsers.currentURL(of: appElement) : nil
        // Browsers key on the URL to tell tabs apart; a browser without a readable URL is never cached.
        let cacheKey = "\(app.processIdentifier)-\(bundleID ?? "")-\(url ?? "")-\(focusedWindow.flatMap { AX.string($0, kAXTitleAttribute) } ?? "")"
        let isCacheable = !Browsers.contains(bundleID) || url != nil

        if isCacheable, let entry = lock.withLock({ cache[cacheKey] }), Date().timeIntervalSince(entry.date) < Self.cacheTTL {
            return .success(entry.elements)
        }

        // Only the focused window: extracting the whole app would include every browser window and tab.
        let window = focusedWindow ?? (AX.attribute(appElement, kAXWindowsAttribute) as? [AXUIElement])?.first
        let deadline = Date().addingTimeInterval(Self.timeout)
        var elements = deduplicated(traverse(window ?? appElement, windowFrame: window.map { AX.frame($0) }, bundleID: bundleID, depth: 0, deadline: deadline))
        if GoogleSearchFilter.applies(to: url) {
            elements = GoogleSearchFilter.apply(elements)
        }
        debugLog("Extracted \(elements.count) elements from \(bundleID ?? "unknown")")

        if isCacheable {
            lock.withLock { cache[cacheKey] = CacheEntry(elements: elements, date: Date()) }
        }
        return .success(elements)
    }

    private func traverse(_ element: AXUIElement, windowFrame: CGRect?, bundleID: String?, depth: Int, deadline: Date) -> [UIElement] {
        guard depth <= Self.maxDepth else { return [] }
        let attributes = AX.attributes(element, Self.batchedAttributes)
        guard let role = attributes[kAXRoleAttribute] as? String, !Self.prunedRoles.contains(role) else { return [] }

        // Skip subtrees entirely outside the window (zero frames are unknown, not off-screen).
        let frame = AX.frame(element, preloaded: attributes)
        if let windowFrame, role != "AXApplication", attributes[kAXPositionAttribute] != nil, attributes[kAXSizeAttribute] != nil,
           frame != .zero, !windowFrame.intersects(frame) {
            return []
        }

        // Web content (the page's main content): search predicates beat recursion there.
        if role == "AXWebArea" {
            return WebAreaExtractor.extract(from: element)
        }

        let children = attributes[kAXChildrenAttribute] as? [AXUIElement] ?? []
        var elements: [UIElement] = []
        // Pressable leaves outside the whitelist count too (e.g. Messages conversations are AXStaticText with AXPress).
        if Self.clickableRoles.contains(role) || (children.isEmpty && AX.hasPressAction(element)),
           let uiElement = ElementFactory.make(from: element, bundleIdentifier: bundleID, isFromMainContent: false, preloaded: attributes) {
            elements.append(uiElement)
        }

        var descendants = children
        // Finder rows: only the first cell (the file name).
        if bundleID == Browsers.finder, role == "AXRow" {
            descendants = children.first { AX.role($0) == "AXCell" }.map { [$0] } ?? []
        }
        for child in descendants {
            guard Date() < deadline else { break }
            elements += traverse(child, windowFrame: windowFrame, bundleID: bundleID, depth: depth + 1, deadline: deadline)
        }
        return elements
    }

    /// Several AX nodes often describe the same visual element.
    private func deduplicated(_ elements: [UIElement]) -> [UIElement] {
        var seen = Set<String>()
        return elements.filter { element in
            let f = element.frame
            let rounded = [f.minX, f.minY, f.width, f.height].map { ($0 * 10).rounded() / 10 }
            return seen.insert("\(element.title)|\(element.role)|\(rounded)").inserted
        }
    }
}
