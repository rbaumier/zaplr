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

/// Priority levels for filter strategies (lower number = higher priority)
enum FilterPriority: Int, Comparable {
    case highest = 0
    case high = 10
    case medium = 50
    case low = 100
    case lowest = 200

    static func < (lhs: FilterPriority, rhs: FilterPriority) -> Bool {
        return lhs.rawValue < rhs.rawValue
    }
}

/// Protocol for context-aware element filtering strategies
/// Each strategy is completely independent and self-contained
protocol ElementFilterStrategy {
    /// Unique identifier for this strategy
    var id: String { get }

    /// Human-readable name for this strategy
    var name: String { get }

    /// Priority level (lower = runs first)
    var priority: FilterPriority { get }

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

        // Find and apply all applicable strategies, sorted by priority
        let applicableStrategies = strategies
            .filter { $0.appliesTo(context: context) }
            .sorted { $0.priority < $1.priority }

        if applicableStrategies.isEmpty {
            debugLog("   No applicable strategies found - using default behavior")
            return (filtered, startIndex)
        }

        debugLog("   Applying \(applicableStrategies.count) strategies (priority-ordered):")
        for strategy in applicableStrategies {
            debugLog("     • \(strategy.name) (priority: \(strategy.priority.rawValue))")
        }

        for strategy in applicableStrategies {
            let beforeCount = filtered.count
            filtered = strategy.filter(filtered, context: context)
            let afterCount = filtered.count

            debugLog("   [\(strategy.name)] \(beforeCount) → \(afterCount) elements")

            // Get shortcut adjustment (highest priority non-zero wins)
            let adjustedIndex = strategy.shortcutStartIndex(for: filtered, context: context)
            if adjustedIndex > 0 && startIndex == 0 {
                startIndex = adjustedIndex
                debugLog("   [\(strategy.name)] Shortcut start index: \(adjustedIndex)")
            }
        }

        return (filtered, startIndex)
    }

    private func registerDefaultStrategies() {
        register(FinderFilterStrategy())
        register(BrowserContentStrategy())
        register(GoogleSearchStrategy())
    }
}

// MARK: - Finder Strategy

/// Finder-specific filtering: Extraction already handles row filtering, this just adjusts shortcuts
class FinderFilterStrategy: ElementFilterStrategy {
    let id = "finder.cleanup"
    let name = "Finder Cleanup"
    let priority: FilterPriority = .medium

    func appliesTo(context: FilterContext) -> Bool {
        return context.bundleIdentifier == Constants.finderBundleID
    }

    func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
        // Extraction already handles Finder AXRow filtering (only first AXCell per row)
        // No post-processing needed here
        return elements
    }

    func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
        // Find first file/folder item (skip toolbar, sidebar)
        // Look for first AXStaticText in main content area
        for (index, element) in elements.enumerated() {
            if element.hasRole(.staticText) && element.frame.minY > Constants.finderMainContentMinY {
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
    let priority: FilterPriority = .high

    func appliesTo(context: FilterContext) -> Bool {
        guard let bundleID = context.bundleIdentifier else { return false }
        return Constants.supportedBrowsers.contains(bundleID)
    }

    func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
        // Don't filter elements, just adjust start index
        return elements
    }

    func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
        // Strategy: Find first element marked as main content (from AXWebArea detection)
        // This is structure-based detection, not fragile position-based filtering

        for (index, element) in elements.enumerated() {
            if element.isFromMainContent {
                return index
            }
        }

        return 0
    }
}

// MARK: - Composite Strategy

/// Composite strategy that combines multiple strategies
class CompositeFilterStrategy: ElementFilterStrategy {
    let id: String
    let name: String
    let priority: FilterPriority
    private let strategies: [ElementFilterStrategy]

    init(id: String, name: String, priority: FilterPriority, strategies: [ElementFilterStrategy]) {
        self.id = id
        self.name = name
        self.priority = priority
        self.strategies = strategies
    }

    func appliesTo(context: FilterContext) -> Bool {
        // Composite applies if any child strategy applies
        return strategies.contains { $0.appliesTo(context: context) }
    }

    func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
        // Apply all applicable child strategies in order
        var filtered = elements
        for strategy in strategies where strategy.appliesTo(context: context) {
            filtered = strategy.filter(filtered, context: context)
        }
        return filtered
    }

    func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
        // Return first non-zero shortcut index from applicable strategies
        for strategy in strategies where strategy.appliesTo(context: context) {
            let index = strategy.shortcutStartIndex(for: elements, context: context)
            if index > 0 {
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
    let priority: FilterPriority = .highest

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
            // Search results appear below search bar and filters in the main content column
            if element.hasRole(.link) &&
               element.frame.minY > Constants.googleSearchResultsMinY &&
               element.frame.minX > Constants.googleSearchMainContentMinX &&
               element.frame.minX < Constants.googleSearchMainContentMaxX {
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
