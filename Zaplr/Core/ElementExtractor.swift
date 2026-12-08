import AppKit
import ApplicationServices

enum AccessibilityError: Error, Equatable {
    case permissionDenied
    case noFocusedApp
    case notResponding

    var title: String {
        switch self {
        case .permissionDenied: "Accessibility Permission Required"
        case .noFocusedApp: "No Application Focused"
        case .notResponding: "Application Not Responding"
        }
    }

    var message: String {
        switch self {
        case .permissionDenied: "Accessibility permission denied. Please grant Zaplr permission in System Settings > Privacy & Security > Accessibility."
        case .noFocusedApp: "No focused application detected. Please activate an application window and try again."
        case .notResponding: "The application did not answer in time. Try again once it responds."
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
        "AXButton", "AXLink", "AXPopUpButton", "AXCheckBox", "AXRadioButton", "AXTextField",
        "AXTextArea", "AXComboBox", "AXSearchField", "AXRow", "AXTab", "AXRadioGroup", "AXCell",
    ]

    static func extract(from app: NSRunningApplication) -> Result<[UIElement], AccessibilityError> {
        guard AXIsProcessTrusted() else { return .failure(.permissionDenied) }

        let deadline = Date().addingTimeInterval(timeout)
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        let bundleID = app.bundleIdentifier
        // Only the focused window: extracting the whole app would include every browser window and tab.
        let window: AXUIElement?
        do {
            window = try AX.focusedWindow(of: appElement)
        } catch {
            return .failure(.notResponding)
        }
        // A window without a readable frame prunes nothing (an empty rect intersects no frame).
        let windowFrame = window.map { AX.frame($0) }.flatMap { $0.isEmpty ? nil : $0 }
        var elements = deduplicated(traverse(window ?? appElement, visibleFrame: windowFrame, bundleID: bundleID, depth: 0, deadline: deadline))
        if let window, Browsers.contains(bundleID), !isOutOfTime(deadline),
           GoogleSearchFilter.applies(to: Browsers.currentURL(in: window, deadline: deadline)) {
            elements = GoogleSearchFilter.apply(elements, deadline: deadline)
        }
        debugLog("Extracted \(elements.count) elements from \(bundleID ?? "unknown")")
        return .success(elements)
    }

    /// The walk is past its deadline, or its scan was superseded.
    static func isOutOfTime(_ deadline: Date) -> Bool {
        Task.isCancelled || Date() >= deadline
    }

    /// `visibleFrame`: the part of the window this subtree can show, narrowed by every enclosing scroll area.
    private static func traverse(_ element: AXUIElement, visibleFrame: CGRect?, bundleID: String?, depth: Int, deadline: Date) -> [UIElement] {
        guard depth <= maxDepth else { return [] }
        let attributes = AX.attributes(element, ElementFactory.batchedAttributes)
        guard let role = attributes[kAXRoleAttribute] as? String, !prunedRoles.contains(role) else { return [] }

        // Skip subtrees entirely outside the visible frame (empty frames are unknown, not off-screen).
        let frame = AX.frame(preloaded: attributes)
        if let visibleFrame, !frame.isEmpty, !visibleFrame.intersects(frame) {
            return []
        }
        // Content scrolled out of a scroll area keeps its coordinates outside the area.
        let isClipping = !frame.isEmpty && (role == "AXScrollArea" || role == "AXWebArea")
        let childVisibleFrame = isClipping ? visibleFrame?.intersection(frame) ?? frame : visibleFrame

        // Web content (the page's main content): search predicates beat recursion there.
        if role == "AXWebArea" {
            return WebAreaExtractor.extract(from: element, visibleFrame: childVisibleFrame, deadline: deadline)
        }

        var children = attributes[kAXChildrenAttribute] as? [AXUIElement] ?? []
        if role == "AXTable" || role == "AXOutline" {
            children = droppingHiddenRows(of: element, from: children)
        }
        // Finder rows are containers: only their first cell (the file name) is a target.
        if bundleID == Finder.bundleIdentifier, role == "AXRow" {
            let nameCell = children.first { AX.role($0) == "AXCell" }
            return nameCell.map { traverse($0, visibleFrame: childVisibleFrame, bundleID: bundleID, depth: depth + 1, deadline: deadline) } ?? []
        }

        var elements: [UIElement] = []
        // Pressable leaves outside the whitelist count too (e.g. Messages conversations are AXStaticText with AXPress).
        if clickableRoles.contains(role) || (children.isEmpty && AX.hasPressAction(element)),
           case .success(let uiElement) = ElementFactory.make(from: element, attributes: attributes, isWebContent: false, deadline: deadline) {
            elements.append(uiElement)
        }
        for child in children {
            guard !isOutOfTime(deadline) else { break }
            elements += traverse(child, visibleFrame: childVisibleFrame, bundleID: bundleID, depth: depth + 1, deadline: deadline)
        }
        return elements
    }

    /// A table lists every row among its children (thousands in a big Finder folder): keep only the visible ones,
    /// and the header and columns. Two reads instead of one per hidden row.
    private static func droppingHiddenRows(of table: AXUIElement, from children: [AXUIElement]) -> [AXUIElement] {
        guard let visibleRows = AX.attribute(table, kAXVisibleRowsAttribute) as? [AXUIElement],
              let rows = AX.attribute(table, kAXRowsAttribute) as? [AXUIElement],
              rows.count > visibleRows.count else { return children }
        let hiddenRows = Set(rows).subtracting(visibleRows)
        return children.filter { !hiddenRows.contains($0) }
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

/// Bounds a descendant walk by node count and by the extraction deadline (which also ends a superseded scan).
struct NodeBudget {
    private var nodesLeft: Int
    private let deadline: Date

    init(nodes: Int, deadline: Date) {
        nodesLeft = nodes
        self.deadline = deadline
    }

    /// Spends one node; false once the walk must stop.
    mutating func spend() -> Bool {
        guard nodesLeft > 0, !ElementExtractor.isOutOfTime(deadline) else { return false }
        nodesLeft -= 1
        return true
    }
}
