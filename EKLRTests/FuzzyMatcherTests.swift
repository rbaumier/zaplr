import XCTest
@testable import EKLR

final class FuzzyMatcherTests: XCTestCase {
    func testBasicMatch() {
        let matcher = FuzzyMatcher()
        let candidates = ["Hello World", "Help", "Helicopter"]
        let results = matcher.match(query: "hel", candidates: candidates)

        XCTAssertEqual(results.count, 3)
        XCTAssertEqual(results[0].text, "Help") // Exact prefix match scores higher
        XCTAssertTrue(results[0].score > results[1].score)
    }
}
