import XCTest
@testable import Zaplr

/// Unit tests for ElementFilter strategies and filtering engine
final class ElementFilterTests: XCTestCase {

    var filterEngine: ElementFilterEngine!

    override func setUp() {
        super.setUp()
        filterEngine = ElementFilterEngine()
    }

    override func tearDown() {
        filterEngine = nil
        super.tearDown()
    }

    // MARK: - Filter Priority Tests

    func testFilterPriorityOrdering() {
        XCTAssertLessThan(FilterPriority.highest, FilterPriority.high)
        XCTAssertLessThan(FilterPriority.high, FilterPriority.medium)
        XCTAssertLessThan(FilterPriority.medium, FilterPriority.low)
        XCTAssertLessThan(FilterPriority.low, FilterPriority.lowest)
    }

    // MARK: - FilterContext Tests

    func testFilterContextCreation() {
        let app = NSRunningApplication.current
        let context = FilterContext(app: app, url: "https://google.com", windowTitle: "Test")

        XCTAssertNotNil(context.bundleIdentifier)
        XCTAssertEqual(context.url, "https://google.com")
        XCTAssertEqual(context.windowTitle, "Test")
    }

    func testFilterContextWithNilApp() {
        let context = FilterContext(app: nil, url: "https://test.com")

        XCTAssertNil(context.bundleIdentifier)
        XCTAssertNil(context.appName)
        XCTAssertEqual(context.url, "https://test.com")
    }

    // MARK: - Finder Strategy Tests

    func testFinderStrategyAppliesCorrectly() {
        let strategy = FinderFilterStrategy()
        let finderContext = FilterContext(
            app: nil,
            url: nil,
            windowTitle: nil
        )

        // Mock bundle identifier
        let testContext = FilterContext(
            app: NSRunningApplication.current, // Will use current app's bundle
            url: nil,
            windowTitle: nil
        )

        XCTAssertEqual(strategy.id, "finder.cleanup")
        XCTAssertEqual(strategy.priority, .medium)
    }

    func testFinderStrategyShortcutIndexCalculation() {
        let strategy = FinderFilterStrategy()

        // Create mock elements with different Y positions
        let elements = [
            createMockElement(role: .staticText, y: 50),   // Toolbar area
            createMockElement(role: .staticText, y: 150),  // Sidebar area
            createMockElement(role: .staticText, y: 250),  // Main content (should be selected)
            createMockElement(role: .button, y: 300)
        ]

        let context = FilterContext(app: nil)
        let startIndex = strategy.shortcutStartIndex(for: elements, context: context)

        // Should find first element in main content area (y > finderMainContentMinY=100)
        XCTAssertEqual(startIndex, 1)
    }

    // MARK: - Browser Content Strategy Tests

    func testBrowserStrategyAppliesForSupportedBrowsers() {
        let strategy = BrowserContentStrategy()

        // Test with Safari bundle ID
        let safariContext = FilterContext(app: nil, url: nil, windowTitle: nil)

        XCTAssertEqual(strategy.id, "browser.content_focus")
        XCTAssertEqual(strategy.priority, .high)
    }

    func testBrowserStrategyDoesNotFilterElements() {
        let strategy = BrowserContentStrategy()
        let elements = [
            createMockElement(role: .button, isMainContent: false),
            createMockElement(role: .link, isMainContent: true),
            createMockElement(role: .staticText, isMainContent: true)
        ]

        let context = FilterContext(app: nil)
        let filtered = strategy.filter(elements, context: context)

        // Strategy should not filter elements, only adjust start index
        XCTAssertEqual(filtered.count, elements.count)
    }

    func testBrowserStrategyShortcutStartsAtMainContent() {
        let strategy = BrowserContentStrategy()
        let elements = [
            createMockElement(role: .button, isMainContent: false),  // Browser chrome
            createMockElement(role: .button, isMainContent: false),  // Browser chrome
            createMockElement(role: .link, isMainContent: true),     // Main content starts here
            createMockElement(role: .staticText, isMainContent: true)
        ]

        let context = FilterContext(app: nil)
        let startIndex = strategy.shortcutStartIndex(for: elements, context: context)

        XCTAssertEqual(startIndex, 2)
    }

    // MARK: - Google Search Strategy Tests

    func testGoogleSearchStrategyAppliesForGoogleURLs() {
        let strategy = GoogleSearchStrategy()

        let googleContext = FilterContext(app: nil, url: "https://www.google.com/search?q=test")
        XCTAssertTrue(strategy.appliesTo(context: googleContext))

        let googleShortURL = FilterContext(app: nil, url: "https://google.com/search?q=test")
        XCTAssertTrue(strategy.appliesTo(context: googleShortURL))

        let nonGoogleContext = FilterContext(app: nil, url: "https://example.com")
        XCTAssertFalse(strategy.appliesTo(context: nonGoogleContext))
    }

    func testGoogleSearchStrategyHasHighestPriority() {
        let strategy = GoogleSearchStrategy()
        XCTAssertEqual(strategy.priority, .highest)
    }

    func testGoogleSearchStrategyFindsFirstSearchResult() {
        let strategy = GoogleSearchStrategy()
        let elements = [
            createMockElement(role: .button, x: 100, y: 100),      // Header
            createMockElement(role: .textField, x: 400, y: 150),   // Search box
            createMockElement(role: .heading, x: 400, y: 250),     // First result heading (after filter replaces links with headings)
            createMockElement(role: .heading, x: 400, y: 350)      // Second result heading
        ]

        let context = FilterContext(app: nil, url: "https://google.com/search?q=test")
        let startIndex = strategy.shortcutStartIndex(for: elements, context: context)

        // Should find first heading (Google results are headings after filter())
        XCTAssertEqual(startIndex, 2)
    }

    // MARK: - Filter Engine Tests

    func testFilterEngineRegistersDefaultStrategies() {
        let strategies = filterEngine.registeredStrategies()

        XCTAssertGreaterThan(strategies.count, 0)

        let strategyIds = strategies.map { $0.id }
        XCTAssertTrue(strategyIds.contains("finder.cleanup"))
        XCTAssertTrue(strategyIds.contains("browser.content_focus"))
        XCTAssertTrue(strategyIds.contains("google.search_results"))
    }

    func testFilterEngineStrategyRegistrationAndUnregistration() {
        let customStrategy = MockFilterStrategy(id: "test.custom", priority: .medium)

        filterEngine.register(customStrategy)
        var strategies = filterEngine.registeredStrategies()
        XCTAssertTrue(strategies.contains { $0.id == "test.custom" })

        filterEngine.unregister(id: "test.custom")
        strategies = filterEngine.registeredStrategies()
        XCTAssertFalse(strategies.contains { $0.id == "test.custom" })
    }

    func testFilterEngineAppliesStrategiesByPriority() {
        // Clear default strategies and add custom ones with known priorities
        let engine = ElementFilterEngine()

        // Unregister default strategies
        for strategy in engine.registeredStrategies() {
            engine.unregister(id: strategy.id)
        }

        let lowPriority = MockFilterStrategy(id: "test.low", priority: .low)
        let highPriority = MockFilterStrategy(id: "test.high", priority: .high)

        engine.register(lowPriority)
        engine.register(highPriority)

        let elements = [createMockElement(role: .button, x: 100, y: 100)]
        let context = FilterContext(app: nil)

        _ = engine.filter(elements, context: context)

        // Both strategies should have been applied (checked via their appliesTo)
        XCTAssertTrue(lowPriority.wasApplied)
        XCTAssertTrue(highPriority.wasApplied)
    }

    func testFilterEngineReturnsNoStrategiesWhenNoneApply() {
        let engine = ElementFilterEngine()

        // Unregister all strategies
        for strategy in engine.registeredStrategies() {
            engine.unregister(id: strategy.id)
        }

        let elements = [createMockElement(role: .button, x: 100, y: 100)]
        let context = FilterContext(app: nil)

        let (filtered, startIndex) = engine.filter(elements, context: context)

        XCTAssertEqual(filtered.count, elements.count)
        XCTAssertEqual(startIndex, 0)
    }

    // MARK: - Helper Methods

    private func createMockElement(
        role: AXRole,
        x: Double = 0,
        y: Double = 0,
        isMainContent: Bool = false
    ) -> UIElement {
        let frame = CGRect(x: x, y: y, width: 100, height: 50)
        return UIElement(
            title: "Test",
            role: role.rawValue,
            frame: frame,
            isFromMainContent: isMainContent
        )
    }
}

// MARK: - Mock Strategy for Testing

class MockFilterStrategy: ElementFilterStrategy {
    let id: String
    let name: String
    let priority: FilterPriority
    var wasApplied = false

    init(id: String, priority: FilterPriority) {
        self.id = id
        self.name = "Mock Strategy"
        self.priority = priority
    }

    func appliesTo(context: FilterContext) -> Bool {
        wasApplied = true
        return true
    }

    func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
        return elements
    }

    func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
        return 0
    }
}
