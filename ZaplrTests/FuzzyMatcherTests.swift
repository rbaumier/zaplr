import XCTest
@testable import Zaplr

final class FuzzyMatcherTests: XCTestCase {
    func testBasicMatch() {
        let matcher = FuzzyMatcher()
        let candidates = ["Hello World", "Help", "Helicopter"]
        let results = matcher.match(query: "hel", candidates: candidates)

        XCTAssertEqual(results.count, 3)
        XCTAssertEqual(results[0].text, "Help") // Exact prefix match scores higher
        XCTAssertTrue(results[0].score > results[1].score)
    }

    func testPerformanceWith1000Items() {
        let matcher = FuzzyMatcher()
        let candidates = (0..<1000).map { "Item \($0) with some longer text" }

        measure {
            let _ = matcher.match(query: "item", candidates: candidates)
        }

        // Target: < 16ms for 1000 items
    }

    func testCamelCaseBonus() {
        let matcher = FuzzyMatcher()
        let candidates = ["getUserData", "getUser", "get_user_data"]
        let results = matcher.match(query: "gud", candidates: candidates)

        XCTAssertEqual(results[0].text, "getUserData") // CamelCase match should score highest
    }
}
