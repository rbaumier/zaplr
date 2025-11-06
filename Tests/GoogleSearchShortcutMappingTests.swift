import XCTest
import ApplicationServices
@testable import Zaplr

/// Tests that cmd+1-5 shortcuts correctly map to Google Search main results
/// This test MUST prove the actual behavior works end-to-end
class GoogleSearchShortcutMappingTests: XCTestCase {

    func testCmd1PointsToFirstMainResult() throws {
        // This test simulates the EXACT flow when user presses cmd+1
        // It MUST prove that cmd+1 points to a main result link, not navigation

        print("\n=== Testing Google Search Shortcut Mapping ===")

        // Open Google Search in default browser
        let url = URL(string: "https://www.google.com/search?q=test")!
        print("Opening: \(url.absoluteString)")
        NSWorkspace.shared.open(url)

        // Wait for page to load
        print("Waiting for page to load...")
        Thread.sleep(forTimeInterval: 3.0)

        // 1. Extract elements (same as app does)
        let coordinator = setupCoordinator()
        let result = try extractElements(coordinator: coordinator)

        // 2. Get shortcut eligible indices (same as app does)
        let eligibleIndices = result.shortcutEligibleIndices

        print("Total elements extracted: \(result.elements.count)")
        print("Eligible for shortcuts: \(eligibleIndices.count)")
        print("Eligible indices: \(eligibleIndices)")

        // 3. Verify we have at least 5 eligible elements
        XCTAssertGreaterThanOrEqual(eligibleIndices.count, 5,
            "Expected at least 5 eligible elements for cmd+1-5, got \(eligibleIndices.count)")

        // 4. Get the element that cmd+1 would select
        let cmd1Index = eligibleIndices[0]  // cmd+1 = first eligible
        let cmd1Element = result.elements[cmd1Index]

        print("\ncmd+1 would select:")
        print("  Index: \(cmd1Index)")
        print("  Title: \(cmd1Element.title.prefix(60))")
        print("  Role: \(cmd1Element.role)")

        // 5. CRITICAL: Verify it's a main result link
        XCTAssertTrue(cmd1Element.hasRole(.link),
            "cmd+1 element must be a link, got \(cmd1Element.role)")

        XCTAssertTrue(cmd1Element.hasHeadingAsFirstChild(),
            "cmd+1 element must have heading as first child (main result structure)")

        // 6. Verify it's not a navigation link
        let navigationKeywords = ["Skip", "Images", "Videos", "News", "All", "Sign in", "Translate"]
        let isNavigation = navigationKeywords.contains(where: { cmd1Element.title.contains($0) })
        XCTAssertFalse(isNavigation,
            "cmd+1 must NOT point to navigation link '\(cmd1Element.title.prefix(30))'")

        // 7. Verify it looks like a main result (long title)
        XCTAssertGreaterThan(cmd1Element.title.count, 30,
            "Main result should have long title (>30 chars), got \(cmd1Element.title.count)")

        print("\n✅ cmd+1 correctly points to: '\(cmd1Element.title.prefix(60))'")

        // 8. Test cmd+2-5 as well
        for i in 1..<min(5, eligibleIndices.count) {
            let cmdN = i + 1
            let index = eligibleIndices[i]
            let element = result.elements[index]

            print("\ncmd+\(cmdN) would select:")
            print("  Title: \(element.title.prefix(60))")

            XCTAssertTrue(element.hasRole(.link), "cmd+\(cmdN) must be link")
            XCTAssertTrue(element.hasHeadingAsFirstChild(), "cmd+\(cmdN) must have heading as first child")
        }
    }

    // MARK: - Helpers

    private func setupCoordinator() -> ExtractionCoordinator {
        let extractor = AccessibilityExtractor()
        let filterEngine = ElementFilterEngine()
        return ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)
    }

    private func extractElements(coordinator: ExtractionCoordinator) throws -> FilteredExtractionResult {
        // Wait a bit more to ensure browser is ready
        Thread.sleep(forTimeInterval: 1.0)

        // Find browser (should be running now since we just opened URL)
        let apps = NSWorkspace.shared.runningApplications
        let browser = apps.first(where: {
            $0.bundleIdentifier == "com.apple.Safari" ||
            $0.bundleIdentifier == "com.google.Chrome" ||
            $0.bundleIdentifier == "net.imput.helium"
        })

        guard let browser = browser else {
            XCTFail("No browser found after opening URL - this should not happen")
            throw XCTSkip("Browser not found")
        }

        print("Browser: \(browser.localizedName ?? "Unknown")")

        // Extract elements using coordinator (same as app)
        let expectation = XCTestExpectation(description: "Extract elements")
        var extractionResult: Result<FilteredExtractionResult, AccessibilityError>?

        Task {
            extractionResult = await coordinator.extractAndFilter(targetApp: browser, timeout: 5.0)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 10.0)

        guard let result = extractionResult else {
            XCTFail("No extraction result")
            throw XCTSkip("Extraction failed")
        }

        switch result {
        case .success(let filtered):
            // Log the URL
            if let url = filtered.context.url {
                print("URL: \(url)")
                // Should be on Google Search now since we just opened it
                if !url.contains("google") || !url.contains("/search") {
                    print("⚠️ WARNING: URL doesn't look like Google Search, but continuing...")
                }
            } else {
                print("⚠️ WARNING: No URL detected")
            }
            return filtered

        case .failure(let error):
            XCTFail("Extraction failed: \(error)")
            throw XCTSkip("Extraction error: \(error)")
        }
    }
}
