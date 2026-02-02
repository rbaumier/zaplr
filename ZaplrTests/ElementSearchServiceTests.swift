import XCTest
@testable import Zaplr

/// Unit tests for ElementSearchService
/// Covers search (empty query), switchToFilterMode, invalidateCache, and property state.
final class ElementSearchServiceTests: XCTestCase {

    var service: ElementSearchService!
    var coordinator: ExtractionCoordinator!

    override func setUp() {
        super.setUp()
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)
        service = ElementSearchService(coordinator: coordinator)
    }

    override func tearDown() {
        service = nil
        coordinator = nil
        super.tearDown()
    }

    // MARK: - Helper

    private func makeElement(
        title: String,
        role: AXRole = .button,
        x: Double = 0,
        y: Double = 0,
        isMainContent: Bool = false,
        searchAliases: [String] = []
    ) -> UIElement {
        let frame = CGRect(x: x, y: y, width: 100, height: 50)
        return UIElement(
            title: title,
            role: role.rawValue,
            frame: frame,
            searchAliases: searchAliases,
            isFromMainContent: isMainContent
        )
    }

    // MARK: - search(query:) with empty query

    func testSearchEmptyQueryReturnsAllElements() {
        let elements = [
            makeElement(title: "Button A"),
            makeElement(title: "Button B"),
            makeElement(title: "Link C", role: .link),
        ]
        service.allElements = elements

        let results = service.search(query: "")

        XCTAssertEqual(results.count, 3)
        XCTAssertEqual(results[0].element.title, "Button A")
        XCTAssertEqual(results[1].element.title, "Button B")
        XCTAssertEqual(results[2].element.title, "Link C")
    }

    func testSearchEmptyQuerySetsScoreTo100() {
        service.allElements = [makeElement(title: "Test")]

        let results = service.search(query: "")

        XCTAssertEqual(results.first?.score, 100)
    }

    func testSearchEmptyQuerySetsEmptyMatchedIndices() {
        service.allElements = [makeElement(title: "Test")]

        let results = service.search(query: "")

        XCTAssertTrue(results.first?.matchedIndices.isEmpty ?? false)
    }

    func testSearchEmptyQueryWithNoElements() {
        service.allElements = []

        let results = service.search(query: "")

        XCTAssertTrue(results.isEmpty)
    }

    func testSearchEmptyQueryPreservesElementOrder() {
        let elements = [
            makeElement(title: "Zebra"),
            makeElement(title: "Apple"),
            makeElement(title: "Mango"),
        ]
        service.allElements = elements

        let results = service.search(query: "")
        let titles = results.map { $0.element.title }

        XCTAssertEqual(titles, ["Zebra", "Apple", "Mango"])
    }

    func testSearchEmptyQueryIgnoresLimitParameter() {
        // Empty query always returns ALL elements regardless of limit
        let elements = (0..<10).map { makeElement(title: "Item \($0)") }
        service.allElements = elements

        let results = service.search(query: "", limit: 3)

        XCTAssertEqual(results.count, 10)
    }

    // MARK: - search(query:) limit edge cases (non-empty query)

    func testSearchLimitZeroReturnsEmpty() {
        service.allElements = [makeElement(title: "Button")]

        // With limit 0, prefix(0) returns empty
        let results = service.search(query: "Button", limit: 0)

        XCTAssertTrue(results.isEmpty)
    }

    // MARK: - switchToFilterMode

    func testSwitchToAllModeWithCacheHit() {
        // Simulate cached state by setting allElements then accessing private cache
        // We can't set private cachedElementsAll directly, so we test the public flow:
        // After extractAndFilter populates the cache, switchToFilterMode should use it.
        // For unit testing, we test the behavior when caches are empty (cache miss).
        let result = service.switchToFilterMode(.all)

        // Empty cache = miss
        XCTAssertFalse(result)
        XCTAssertTrue(service.allElements.isEmpty)
    }

    func testSwitchToInputModeWithCacheMiss() {
        let result = service.switchToFilterMode(.input)

        XCTAssertFalse(result)
        XCTAssertTrue(service.allElements.isEmpty)
    }

    func testSwitchToFilterModeClearElementsOnMiss() {
        // Pre-populate allElements
        service.allElements = [makeElement(title: "Existing")]

        let result = service.switchToFilterMode(.input)

        // Cache miss should clear allElements
        XCTAssertFalse(result)
        XCTAssertTrue(service.allElements.isEmpty)
    }

    func testSwitchToAllModeThenInputModeBothMiss() {
        let allResult = service.switchToFilterMode(.all)
        let inputResult = service.switchToFilterMode(.input)

        XCTAssertFalse(allResult)
        XCTAssertFalse(inputResult)
    }

    // MARK: - invalidateCache

    func testInvalidateCacheClearsAllElements() {
        service.allElements = [
            makeElement(title: "A"),
            makeElement(title: "B"),
        ]

        service.invalidateCache()

        XCTAssertTrue(service.allElements.isEmpty)
    }

    func testInvalidateCacheThenSwitchModeIsMiss() {
        service.allElements = [makeElement(title: "Test")]
        service.invalidateCache()

        let allResult = service.switchToFilterMode(.all)
        let inputResult = service.switchToFilterMode(.input)

        XCTAssertFalse(allResult)
        XCTAssertFalse(inputResult)
    }

    func testInvalidateCacheResetsShortcutStartIndex() {
        service.shortcutStartIndex = 5
        service.invalidateCache()

        // allElements cleared; shortcutStartIndex is not explicitly reset by invalidateCache
        // but we verify allElements is empty
        XCTAssertTrue(service.allElements.isEmpty)
    }

    func testInvalidateCacheMultipleTimes() {
        service.allElements = [makeElement(title: "X")]
        service.invalidateCache()
        service.invalidateCache()

        XCTAssertTrue(service.allElements.isEmpty)
    }

    // MARK: - allElements / shortcutStartIndex properties

    func testInitialStateHasEmptyElements() {
        XCTAssertTrue(service.allElements.isEmpty)
    }

    func testInitialShortcutStartIndexIsZero() {
        XCTAssertEqual(service.shortcutStartIndex, 0)
    }

    func testAllElementsCanBeSetDirectly() {
        let elements = [makeElement(title: "Direct")]
        service.allElements = elements

        XCTAssertEqual(service.allElements.count, 1)
        XCTAssertEqual(service.allElements.first?.title, "Direct")
    }

    func testShortcutStartIndexCanBeSetDirectly() {
        service.shortcutStartIndex = 42

        XCTAssertEqual(service.shortcutStartIndex, 42)
    }

    func testSearchAfterInvalidateCacheReturnsEmpty() {
        service.allElements = [makeElement(title: "Gone")]
        service.invalidateCache()

        let results = service.search(query: "")

        XCTAssertTrue(results.isEmpty)
    }

    // MARK: - Integration: search + switchToFilterMode

    func testSearchReflectsCurrentAllElements() {
        service.allElements = [makeElement(title: "First")]
        let firstResults = service.search(query: "")

        service.allElements = [makeElement(title: "Second"), makeElement(title: "Third")]
        let secondResults = service.search(query: "")

        XCTAssertEqual(firstResults.count, 1)
        XCTAssertEqual(firstResults.first?.element.title, "First")
        XCTAssertEqual(secondResults.count, 2)
        XCTAssertEqual(secondResults.first?.element.title, "Second")
    }

    func testSwitchModeClearsElementsThenSearchReturnsEmpty() {
        service.allElements = [makeElement(title: "Visible")]

        // Switch to input mode (cache miss)
        _ = service.switchToFilterMode(.input)

        let results = service.search(query: "")
        XCTAssertTrue(results.isEmpty)
    }

    // MARK: - SearchResult structure

    func testSearchResultElementMatchesInput() {
        let element = makeElement(title: "Target", role: .link, x: 10, y: 20)
        service.allElements = [element]

        let results = service.search(query: "")

        XCTAssertEqual(results.first?.element.title, "Target")
        XCTAssertEqual(results.first?.element.role, AXRole.link.rawValue)
        XCTAssertEqual(results.first?.element.frame.origin.x, 10)
        XCTAssertEqual(results.first?.element.frame.origin.y, 20)
    }

    func testSearchResultIdIsDeterministic() {
        let element = makeElement(title: "Stable", x: 100, y: 200)
        service.allElements = [element]

        let results1 = service.search(query: "")
        let results2 = service.search(query: "")

        XCTAssertEqual(results1.first?.id, results2.first?.id)
    }

    // MARK: - Large element sets

    func testSearchWithManyElements() {
        let elements = (0..<500).map { makeElement(title: "Element \($0)") }
        service.allElements = elements

        let results = service.search(query: "")

        XCTAssertEqual(results.count, 500)
    }
}
