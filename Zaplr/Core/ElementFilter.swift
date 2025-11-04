import Foundation
import AppKit

// MARK: - Filter Context

/// Context information for filtering decisions
struct FilterContext {
    let bundleIdentifier: String?
    let appName: String?
    let url: String?
    let windowTitle: String?

    init(app: NSRunningApplication?, url: String? = nil, windowTitle: String? = nil) {
        self.bundleIdentifier = app?.bundleIdentifier
        self.appName = app?.localizedName
        self.url = url
        self.windowTitle = windowTitle
    }
}

// MARK: - Filter Strategy Protocol

/// Protocol for context-aware element filtering strategies
/// Each strategy is completely independent and self-contained
protocol ElementFilterStrategy {
    /// Unique identifier for this strategy
    var id: String { get }

    /// Human-readable name for this strategy
    var name: String { get }

    /// Determines if this strategy applies to the given context
    func appliesTo(context: FilterContext) -> Bool

    /// Filters elements based on strategy rules
    /// Returns filtered array (or original if no changes needed)
    func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement]

    /// Determines the starting index for numbered shortcuts (cmd+1..9)
    /// Returns 0 if strategy doesn't adjust shortcuts
    func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int
}

// MARK: - Filter Engine

/// Main filtering engine with strategy registration system
class ElementFilterEngine {
    private var strategies: [ElementFilterStrategy] = []

    init() {
        // Register default strategies
        registerDefaultStrategies()
    }

    /// Register a new filter strategy
    func register(_ strategy: ElementFilterStrategy) {
        strategies.append(strategy)
        debugLog("🔧 Registered filter strategy: \(strategy.name) (id: \(strategy.id))")
    }

    /// Unregister a strategy by ID
    func unregister(id: String) {
        strategies.removeAll { $0.id == id }
        debugLog("🔧 Unregistered filter strategy: \(id)")
    }

    /// Get all registered strategies
    func registeredStrategies() -> [ElementFilterStrategy] {
        return strategies
    }

    /// Apply all applicable strategies to filter elements
    func filter(_ elements: [UIElement], context: FilterContext) -> (filtered: [UIElement], shortcutStartIndex: Int) {
        var filtered = elements
        var startIndex = 0

        debugLog("🔍 Filtering \(elements.count) elements with context:")
        debugLog("   Bundle: \(context.bundleIdentifier ?? "nil")")
        debugLog("   URL: \(context.url ?? "nil")")

        // Find and apply all applicable strategies
        let applicableStrategies = strategies.filter { $0.appliesTo(context: context) }

        if applicableStrategies.isEmpty {
            debugLog("   No applicable strategies found - using default behavior")
            return (filtered, startIndex)
        }

        debugLog("   Applying \(applicableStrategies.count) strategies: \(applicableStrategies.map { $0.name }.joined(separator: ", "))")

        for strategy in applicableStrategies {
            let beforeCount = filtered.count
            filtered = strategy.filter(filtered, context: context)
            let afterCount = filtered.count

            debugLog("   [\(strategy.name)] \(beforeCount) → \(afterCount) elements")

            // Get shortcut adjustment (first non-zero wins)
            let adjustedIndex = strategy.shortcutStartIndex(for: filtered, context: context)
            if adjustedIndex > 0 && startIndex == 0 {
                startIndex = adjustedIndex
                debugLog("   [\(strategy.name)] Shortcut start index: \(adjustedIndex)")
            }
        }

        return (filtered, startIndex)
    }

    private func debugLog(_ message: String) {
        let logPath = "/tmp/zaplr-debug.log"
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        let logMessage = "[\(timestamp)] \(message)\n"
        if let data = logMessage.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: logPath) {
                if let fileHandle = FileHandle(forWritingAtPath: logPath) {
                    fileHandle.seekToEndOfFile()
                    fileHandle.write(data)
                    fileHandle.closeFile()
                }
            } else {
                try? data.write(to: URL(fileURLWithPath: logPath))
            }
        }
    }

    private func registerDefaultStrategies() {
        register(FinderFilterStrategy())
        register(BrowserContentStrategy())
        register(GoogleSearchStrategy())
    }
}

// MARK: - Finder Strategy

/// Finder-specific filtering: Hide outline rows, keep only file/folder names
class FinderFilterStrategy: ElementFilterStrategy {
    let id = "finder.cleanup"
    let name = "Finder Cleanup"

    func appliesTo(context: FilterContext) -> Bool {
        return context.bundleIdentifier == "com.apple.finder"
    }

    func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
        return elements.filter { element in
            // Hide outline rows (structural containers)
            if element.role == "AXOutlineRow" {
                return false
            }

            // Keep only meaningful content
            let allowedRoles = [
                "AXStaticText",  // File/folder names
                "AXButton",      // Action buttons
                "AXTextField"    // Search field
            ]

            return allowedRoles.contains(element.role)
        }
    }

    func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
        // Find first file/folder item (skip toolbar, sidebar)
        for (index, element) in elements.enumerated() {
            if element.role == "AXStaticText" && element.frame.minY > 100 {
                return index
            }
        }
        return 0
    }
}

// MARK: - Browser Content Strategy

/// Browser strategy: Start shortcuts from main web content, not browser chrome
class BrowserContentStrategy: ElementFilterStrategy {
    let id = "browser.content_focus"
    let name = "Browser Content Focus"

    private let browserBundleIDs = [
        "com.apple.Safari",
        "com.google.Chrome",
        "com.microsoft.edgemac",
        "org.mozilla.firefox",
        "com.brave.Browser",
        "com.vivaldi.Vivaldi",
        "company.thebrowser.Browser"
    ]

    func appliesTo(context: FilterContext) -> Bool {
        guard let bundleID = context.bundleIdentifier else { return false }
        return browserBundleIDs.contains(bundleID)
    }

    func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
        // Don't filter elements, just adjust start index
        return elements
    }

    func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
        // Strategy: Find first web content element (after browser chrome)
        // Look for elements in main content area (below toolbar/tabs)

        for (index, element) in elements.enumerated() {
            // Web content typically starts below toolbar area (~150px)
            // Look for links, buttons, or form elements
            if (element.role == "AXLink" ||
                element.role == "AXButton" ||
                element.role == "AXTextField") &&
               element.frame.minY > 150 {
                return index
            }
        }

        return 0
    }
}

// MARK: - Google Search Strategy

/// Google Search strategy: cmd+1 points to first search result
class GoogleSearchStrategy: ElementFilterStrategy {
    let id = "google.search_results"
    let name = "Google Search Results"

    func appliesTo(context: FilterContext) -> Bool {
        guard let url = context.url else { return false }
        return url.contains("google.com/search") || url.contains("google.") && url.contains("/search")
    }

    func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
        // Don't filter elements
        return elements
    }

    func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
        // Strategy: Find first search result link
        // Google search results are typically AXLink elements below the search bar

        for (index, element) in elements.enumerated() {
            // Search results appear below ~200px (after search bar and filters)
            // and in the main content column (roughly center of page)
            if element.role == "AXLink" &&
               element.frame.minY > 200 &&
               element.frame.minX > 100 &&
               element.frame.minX < 900 {
                return index
            }
        }

        return 0
    }
}

// MARK: - Example: How to add a new strategy
/*

 To add a new filter strategy:

 1. Create a new class conforming to ElementFilterStrategy
 2. Implement the required methods
 3. Register it in ElementFilterEngine.registerDefaultStrategies()

 Example:

 class SlackChannelStrategy: ElementFilterStrategy {
     let id = "slack.channels"
     let name = "Slack Channels"

     func appliesTo(context: FilterContext) -> Bool {
         return context.bundleIdentifier == "com.tinyspeck.slackmacgap"
     }

     func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
         // Hide sidebar, keep only channel content
         return elements.filter { $0.frame.minX > 250 }
     }

     func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
         // Start from first message
         for (index, element) in elements.enumerated() {
             if element.role == "AXStaticText" && element.frame.minX > 250 {
                 return index
             }
         }
         return 0
     }
 }

 Then register: engine.register(SlackChannelStrategy())

 */
