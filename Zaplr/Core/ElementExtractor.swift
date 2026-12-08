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
/// Runs off the main thread; stops early when its task is cancelled or after `timeout`.
enum ElementExtractor {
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

    static func extract(from targetApp: NSRunningApplication?) -> Result<[UIElement], AccessibilityError> {
        guard AXIsProcessTrusted() else { return .failure(.permissionDenied) }
        guard let app = targetApp ?? NSWorkspace.shared.frontmostApplication else { return .failure(.noFocusedApp) }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        let bundleID = app.bundleIdentifier
        // Only the focused window: extracting the whole app would include every browser window and tab.
        let window = AX.element(appElement, kAXFocusedWindowAttribute) ?? (AX.attribute(appElement, kAXWindowsAttribute) as? [AXUIElement])?.first
        let deadline = Date().addingTimeInterval(timeout)
        var elements = deduplicated(traverse(window ?? appElement, windowFrame: window.map { AX.frame($0) }, bundleID: bundleID, depth: 0, deadline: deadline))
        if Browsers.contains(bundleID), GoogleSearchFilter.applies(to: window.flatMap(Browsers.currentURL)) {
            elements = GoogleSearchFilter.apply(elements)
        }
        debugLog("Extracted \(elements.count) elements from \(bundleID ?? "unknown")")
        return .success(elements)
    }

    /// The walk is past its deadline, or its scan was superseded.
    static func isOutOfTime(_ deadline: Date) -> Bool {
        Task.isCancelled || Date() >= deadline
    }

    private static func traverse(_ element: AXUIElement, windowFrame: CGRect?, bundleID: String?, depth: Int, deadline: Date) -> [UIElement] {
        guard depth <= maxDepth else { return [] }
        let attributes = AX.attributes(element, batchedAttributes)
        guard let role = attributes[kAXRoleAttribute] as? String, !prunedRoles.contains(role) else { return [] }

        // Skip subtrees entirely outside the window (zero frames are unknown, not off-screen).
        let frame = AX.frame(element, preloaded: attributes)
        if let windowFrame, role != "AXApplication", attributes[kAXPositionAttribute] != nil, attributes[kAXSizeAttribute] != nil,
           frame != .zero, !windowFrame.intersects(frame) {
            return []
        }

        // Web content (the page's main content): search predicates beat recursion there.
        if role == "AXWebArea" {
            return WebAreaExtractor.extract(from: element, deadline: deadline)
        }

        let children = attributes[kAXChildrenAttribute] as? [AXUIElement] ?? []
        // Finder rows are containers: only their first cell (the file name) is a target.
        if bundleID == Browsers.finder, role == "AXRow" {
            let nameCell = children.first { AX.role($0) == "AXCell" }
            return nameCell.map { traverse($0, windowFrame: windowFrame, bundleID: bundleID, depth: depth + 1, deadline: deadline) } ?? []
        }

        var elements: [UIElement] = []
        // Pressable leaves outside the whitelist count too (e.g. Messages conversations are AXStaticText with AXPress).
        if clickableRoles.contains(role) || (children.isEmpty && AX.hasPressAction(element)),
           let uiElement = ElementFactory.make(from: element, isFromMainContent: false, preloaded: attributes) {
            elements.append(uiElement)
        }
        for child in children {
            guard !isOutOfTime(deadline) else { break }
            elements += traverse(child, windowFrame: windowFrame, bundleID: bundleID, depth: depth + 1, deadline: deadline)
        }
        return elements
    }

    /// Several AX nodes often describe the same visual element.
    private static func deduplicated(_ elements: [UIElement]) -> [UIElement] {
        var seen = Set<String>()
        return elements.filter { element in
            let f = element.frame
            let rounded = [f.minX, f.minY, f.width, f.height].map { ($0 * 10).rounded() / 10 }
            return seen.insert("\(element.title)|\(element.role)|\(rounded)").inserted
        }
    }
}
