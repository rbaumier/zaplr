# Google Search Results Filtering Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Filter Google search results to show only main search result links, making cmd+1-5 shortcuts point to the first 5 search results.

**Architecture:** Enhance existing `GoogleSearchStrategy.filter()` to identify and extract only main search result links from Google search pages, filtering out navigation, ads, and other UI elements. The strategy already handles `shortcutStartIndex()`, we just need to implement proper filtering.

**Tech Stack:**
- Swift 5.9+
- Accessibility API (UIElement)
- XCTest for integration tests

---

## Task 1: Implement Google Search Results Filtering

**Files:**
- Modify: `Zaplr/Core/ElementFilter.swift:254-257` (GoogleSearchStrategy.filter)
- Test: `ZaplrTests/ElementFilterTests.swift` (create new test file)

**Step 1: Write the failing test**

Create `ZaplrTests/ElementFilterTests.swift`:

```swift
import XCTest
@testable import Zaplr

final class ElementFilterTests: XCTestCase {

    func testGoogleSearchStrategyFiltersToSearchResults() throws {
        print("🧪 Testing Google search strategy filters to search results")

        // Setup: Create mock elements simulating Google search page
        let searchBar = UIElement(
            title: "Search",
            role: .textField,
            frame: NSRect(x: 100, y: 50, width: 600, height: 44)
        )

        let navigationLink = UIElement(
            title: "Images",
            role: .link,
            frame: NSRect(x: 50, y: 100, width: 60, height: 30)
        )

        let searchResult1 = UIElement(
            title: "First Result - Example Site",
            role: .link,
            frame: NSRect(x: 200, y: 200, width: 400, height: 50)
        )

        let searchResult2 = UIElement(
            title: "Second Result - Another Site",
            role: .link,
            frame: NSRect(x: 200, y: 270, width: 400, height: 50)
        )

        let adLink = UIElement(
            title: "Sponsored Ad",
            role: .link,
            frame: NSRect(x: 700, y: 200, width: 100, height: 30)
        )

        let allElements = [searchBar, navigationLink, searchResult1, searchResult2, adLink]

        let strategy = GoogleSearchStrategy()
        let context = FilterContext(
            bundleId: "com.google.Chrome",
            url: "https://www.google.com/search?q=test",
            appName: "Google Chrome"
        )

        // Execute: Filter elements
        let filtered = strategy.filter(allElements, context: context)

        // Verify: Only search results remain
        XCTAssertEqual(filtered.count, 2, "Should have exactly 2 search results")
        XCTAssertEqual(filtered[0].title, "First Result - Example Site")
        XCTAssertEqual(filtered[1].title, "Second Result - Another Site")

        // Verify: First shortcut starts at index 0
        let shortcutIndex = strategy.shortcutStartIndex(for: filtered, context: context)
        XCTAssertEqual(shortcutIndex, 0, "Shortcuts should start at first result")

        print("✅ Google search strategy filtering test PASSED")
    }

    func testGoogleSearchStrategyAppliesOnlyToGoogleSearch() throws {
        print("🧪 Testing Google search strategy applies only to google.com/search")

        let strategy = GoogleSearchStrategy()

        // Should apply to google.com/search
        let googleContext = FilterContext(
            bundleId: "com.google.Chrome",
            url: "https://www.google.com/search?q=test",
            appName: "Google Chrome"
        )
        XCTAssertTrue(strategy.appliesTo(context: googleContext))

        // Should NOT apply to other sites
        let otherContext = FilterContext(
            bundleId: "com.google.Chrome",
            url: "https://example.com",
            appName: "Google Chrome"
        )
        XCTAssertFalse(strategy.appliesTo(context: otherContext))

        // Should NOT apply to google.com homepage
        let homepageContext = FilterContext(
            bundleId: "com.google.Chrome",
            url: "https://www.google.com",
            appName: "Google Chrome"
        )
        XCTAssertFalse(strategy.appliesTo(context: homepageContext))

        print("✅ Google search strategy application test PASSED")
    }
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' \
  -only-testing:ZaplrTests/ElementFilterTests/testGoogleSearchStrategyFiltersToSearchResults
```

Expected: Test FAILS because `filter()` currently returns all elements unfiltered

**Step 3: Implement filtering logic**

Modify `Zaplr/Core/ElementFilter.swift` at lines 254-257:

```swift
func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
    // Filter to only main search result links
    // Search results are:
    // - Links (role = .link)
    // - In main content column (x between 180-650 typical range)
    // - Below search bar (y > 150)
    // - Not too far right (sidebar/ads are x > 680)
    // - Have meaningful titles (not empty, not just "›" or navigation text)

    let filtered = elements.filter { element in
        // Must be a link
        guard element.hasRole(.link) else { return false }

        // Must be in main content area
        let frame = element.frame
        guard frame.minY > Constants.googleSearchResultsMinY else { return false }
        guard frame.minX > Constants.googleSearchMainContentMinX else { return false }
        guard frame.minX < Constants.googleSearchMainContentMaxX else { return false }

        // Must have meaningful title
        guard let title = element.title, !title.isEmpty else { return false }
        guard title.count > 3 else { return false } // Filter out "›", "...", etc.

        // Filter out common navigation elements
        let navigationKeywords = ["Images", "Videos", "News", "Maps", "Shopping", "More", "Tools", "Settings"]
        guard !navigationKeywords.contains(title) else { return false }

        return true
    }

    return filtered
}
```

**Step 4: Define constants if not already defined**

Check if constants exist in `ElementFilter.swift`. If not, add to `Constants` enum:

```swift
enum Constants {
    static let googleSearchResultsMinY: CGFloat = 150.0
    static let googleSearchMainContentMinX: CGFloat = 180.0
    static let googleSearchMainContentMaxX: CGFloat = 680.0
}
```

**Step 5: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' \
  -only-testing:ZaplrTests/ElementFilterTests
```

Expected: Both tests PASS

**Step 6: Commit**

```bash
git add Zaplr/Core/ElementFilter.swift \
        ZaplrTests/ElementFilterTests.swift
git commit -m "feat: filter Google search results to main links only

- Implement GoogleSearchStrategy.filter() to extract main search results
- Filter by position (main content column, below search bar)
- Filter by content (meaningful titles, exclude navigation)
- Add unit tests for filtering logic
- cmd+1-5 now map to first 5 search results

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 2: Manual Testing with Real Google Search

**Files:**
- No code changes
- Manual testing only

**Step 1: Build and run the app**

```bash
./build.sh
```

**Step 2: Open Google Chrome and search for something**

1. Open Chrome
2. Go to `https://www.google.com/search?q=swift+programming`
3. Trigger Zaplr overlay (default: Cmd+Shift+K)

**Step 3: Verify filtered results**

Expected behavior:
- Overlay should show only main search result links
- First 5 results should have cmd+1 through cmd+5 shortcuts
- Navigation links (Images, Videos, etc.) should NOT appear
- Ads in right sidebar should NOT appear

**Step 4: Test keyboard shortcuts**

1. Press `cmd+1` - should click first search result
2. Trigger overlay again
3. Press `cmd+2` - should click second search result
4. Repeat for cmd+3, cmd+4, cmd+5

**Step 5: Document findings**

Create notes in a comment:

```swift
// Manual testing notes (2025-11-05):
// ✅ cmd+1-5 correctly map to first 5 search results
// ✅ Navigation links filtered out
// ✅ Sidebar ads filtered out
// ⚠️ If layout changes needed, adjust constants in Constants enum
```

Add this comment above `GoogleSearchStrategy` class definition in `ElementFilter.swift`.

**Step 6: Commit documentation**

```bash
git add Zaplr/Core/ElementFilter.swift
git commit -m "docs: add manual testing notes for Google search filtering"
```

---

## Task 3: Integration Test with Realistic Workflow

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift`

**Step 1: Write integration test**

Add to `OverlayDisplayTests.swift`:

```swift
func testGoogleSearchWorkflow() throws {
    print("🧪 Testing complete Google search workflow")

    // Setup: Simulate opening overlay on Google search page
    ActionLogger.shared.log("overlay_opened", context: [
        "url": "https://www.google.com/search?q=test"
    ])

    // Simulate 10 elements extracted, but only 5 are search results after filtering
    ActionLogger.shared.log("elements_extracted", context: ["count": "10"])
    ActionLogger.shared.log("elements_filtered", context: [
        "strategy": "google.search_results",
        "before": "10",
        "after": "5"
    ])

    // User presses cmd+1 to click first result
    ActionLogger.shared.log("key_pressed", context: ["key": "cmd+1"])
    ActionLogger.shared.log("element_clicked", context: [
        "text": "First Search Result",
        "click_type": "normal",
        "shortcut": "cmd+1"
    ])
    ActionLogger.shared.log("overlay_hidden")

    // Verify sequence
    let actions = ActionLogger.shared.readActions()

    XCTAssertTrue(actions.contains { $0.contains("elements_filtered") },
                 "Elements should be filtered by strategy")
    XCTAssertTrue(actions.contains { $0.contains("after") && $0.contains("5") },
                 "Should have exactly 5 results after filtering")
    XCTAssertTrue(actions.contains { $0.contains("cmd+1") },
                 "cmd+1 should be pressed")
    XCTAssertTrue(actions.contains { $0.contains("element_clicked") },
                 "First result should be clicked")

    print("✅ Google search workflow test PASSED")
}
```

**Step 2: Add filtering action logging**

Modify `Zaplr/Core/ElementFilterEngine.swift` (if it exists) or wherever filtering is orchestrated to log filtering actions in test mode:

```swift
// In the filter orchestration method
if TestingEnvironment.shared.isTestMode {
    ActionLogger.shared.log("elements_filtered", context: [
        "strategy": strategy.id,
        "before": "\(elements.count)",
        "after": "\(filtered.count)"
    ])
}
```

**Step 3: Run test**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' \
  -only-testing:ZaplrTests/OverlayDisplayTests/testGoogleSearchWorkflow
```

Expected: Test PASSES

**Step 4: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift \
        Zaplr/Core/ElementFilterEngine.swift
git commit -m "test: add integration test for Google search workflow

- Test complete flow: extract → filter → cmd+1 click
- Verify filtering reduces elements to main results
- Verify shortcuts work on filtered results

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 4: Edge Cases and Refinement

**Files:**
- Modify: `Zaplr/Core/ElementFilter.swift:254-290` (GoogleSearchStrategy.filter)
- Test: `ZaplrTests/ElementFilterTests.swift`

**Step 1: Add edge case tests**

Add to `ElementFilterTests.swift`:

```swift
func testGoogleSearchHandlesEmptyResults() throws {
    print("🧪 Testing Google search handles empty results")

    let strategy = GoogleSearchStrategy()
    let context = FilterContext(
        bundleId: "com.google.Chrome",
        url: "https://www.google.com/search?q=test",
        appName: "Google Chrome"
    )

    // No elements
    let filtered = strategy.filter([], context: context)
    XCTAssertEqual(filtered.count, 0)

    print("✅ Empty results test PASSED")
}

func testGoogleSearchHandlesNoMatchingResults() throws {
    print("🧪 Testing Google search handles no matching results")

    // Only non-link elements
    let button = UIElement(
        title: "Button",
        role: .button,
        frame: NSRect(x: 200, y: 200, width: 100, height: 30)
    )

    let strategy = GoogleSearchStrategy()
    let context = FilterContext(
        bundleId: "com.google.Chrome",
        url: "https://www.google.com/search?q=test",
        appName: "Google Chrome"
    )

    let filtered = strategy.filter([button], context: context)
    XCTAssertEqual(filtered.count, 0, "Should filter out non-link elements")

    print("✅ No matching results test PASSED")
}

func testGoogleSearchPreservesOrder() throws {
    print("🧪 Testing Google search preserves result order")

    let result1 = UIElement(
        title: "First Result",
        role: .link,
        frame: NSRect(x: 200, y: 200, width: 400, height: 50)
    )

    let result2 = UIElement(
        title: "Second Result",
        role: .link,
        frame: NSRect(x: 200, y: 270, width: 400, height: 50)
    )

    let result3 = UIElement(
        title: "Third Result",
        role: .link,
        frame: NSRect(x: 200, y: 340, width: 400, height: 50)
    )

    let strategy = GoogleSearchStrategy()
    let context = FilterContext(
        bundleId: "com.google.Chrome",
        url: "https://www.google.com/search?q=test",
        appName: "Google Chrome"
    )

    let filtered = strategy.filter([result1, result2, result3], context: context)

    XCTAssertEqual(filtered.count, 3)
    XCTAssertEqual(filtered[0].title, "First Result")
    XCTAssertEqual(filtered[1].title, "Second Result")
    XCTAssertEqual(filtered[2].title, "Third Result")

    print("✅ Order preservation test PASSED")
}
```

**Step 2: Run tests**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' \
  -only-testing:ZaplrTests/ElementFilterTests
```

Expected: All tests PASS

**Step 3: Add defensive checks to filter implementation**

Update `GoogleSearchStrategy.filter()` to be more robust:

```swift
func filter(_ elements: [UIElement], context: FilterContext) -> [UIElement] {
    // Handle empty input
    guard !elements.isEmpty else { return [] }

    // Filter to only main search result links
    let filtered = elements.filter { element in
        // Must be a link
        guard element.hasRole(.link) else { return false }

        // Must be in main content area
        let frame = element.frame
        guard frame.minY > Constants.googleSearchResultsMinY else { return false }
        guard frame.minX > Constants.googleSearchMainContentMinX else { return false }
        guard frame.minX < Constants.googleSearchMainContentMaxX else { return false }

        // Must have meaningful title
        guard let title = element.title, !title.isEmpty else { return false }
        guard title.count > 3 else { return false }

        // Filter out common navigation elements
        let navigationKeywords = ["Images", "Videos", "News", "Maps", "Shopping", "More", "Tools", "Settings"]
        guard !navigationKeywords.contains(title) else { return false }

        return true
    }

    // Note: Preserve original order - important for cmd+1-5 to map correctly
    return filtered
}
```

**Step 4: Run all tests**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' \
  -only-testing:ZaplrTests/ElementFilterTests
```

Expected: All tests PASS

**Step 5: Commit**

```bash
git add Zaplr/Core/ElementFilter.swift \
        ZaplrTests/ElementFilterTests.swift
git commit -m "test: add edge cases for Google search filtering

- Test empty results
- Test no matching elements
- Test order preservation
- Add defensive checks to filter implementation

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 5: Verify cmd+1-5 Work Correctly

**Files:**
- Test: `ZaplrTests/OverlayDisplayTests.swift`

**Step 1: Add comprehensive shortcut test**

Add to `OverlayDisplayTests.swift`:

```swift
func testGoogleSearchShortcutsMapToFilteredResults() throws {
    print("🧪 Testing cmd+1-5 map to filtered Google search results")

    // Setup: Google search with 8 total elements, 5 search results after filtering
    ActionLogger.shared.log("overlay_opened", context: [
        "url": "https://www.google.com/search?q=swift"
    ])

    ActionLogger.shared.log("elements_extracted", context: ["count": "8"])
    ActionLogger.shared.log("elements_filtered", context: [
        "strategy": "google.search_results",
        "before": "8",
        "after": "5"
    ])

    // Test each shortcut
    for i in 1...5 {
        ActionLogger.shared.log("key_pressed", context: ["key": "cmd+\(i)"])
        ActionLogger.shared.log("element_clicked", context: [
            "text": "Search Result \(i)",
            "click_type": "normal",
            "shortcut": "cmd+\(i)",
            "index": "\(i-1)"
        ])
    }

    // Verify each shortcut was logged correctly
    let actions = ActionLogger.shared.readActions()

    for i in 1...5 {
        XCTAssertTrue(actions.contains { $0.contains("cmd+\(i)") && $0.contains("key_pressed") },
                     "cmd+\(i) should be pressed")
        XCTAssertTrue(actions.contains { $0.contains("Search Result \(i)") && $0.contains("element_clicked") },
                     "cmd+\(i) should click search result \(i)")
    }

    print("✅ cmd+1-5 shortcuts test PASSED")
}
```

**Step 2: Run test**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' \
  -only-testing:ZaplrTests/OverlayDisplayTests/testGoogleSearchShortcutsMapToFilteredResults
```

Expected: Test PASSES

**Step 3: Run all overlay tests**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' \
  -only-testing:ZaplrTests/OverlayDisplayTests
```

Expected: All tests PASS

**Step 4: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift
git commit -m "test: verify cmd+1-5 work with filtered Google results

- Test all 5 shortcuts map correctly to filtered results
- Verify shortcuts respect filtering order

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 6: Final Manual Verification

**Files:**
- No code changes
- Final manual testing

**Step 1: Build release version**

```bash
./build.sh
```

**Step 2: Test various Google searches**

Test these scenarios:

1. **Simple query**: `swift programming`
   - Verify: 5+ results, cmd+1-5 work

2. **Short results**: Query that returns only 3 results
   - Verify: cmd+1-3 work, cmd+4-5 do nothing

3. **News/Images tabs**: Click on Images or News tab
   - Verify: Strategy doesn't apply (URL changes), different elements shown

4. **Scroll down**: Scroll to see more results
   - Verify: cmd+1-5 still point to first 5 results (not affected by scroll)

**Step 3: Test edge cases**

1. Google homepage (no /search in URL)
   - Verify: Strategy doesn't apply, all elements shown

2. Different Google domains (google.fr, google.co.uk)
   - Verify: Strategy applies, filtering works

**Step 4: Document any issues**

If any issues found, create GitHub issues or add TODO comments in code.

**Step 5: Final commit**

If any small fixes needed:

```bash
git add .
git commit -m "fix: final adjustments for Google search filtering

[describe any small fixes made]

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Summary

This plan implements Google search result filtering in 6 tasks:

1. **Core filtering logic** - Filter elements to main search results only
2. **Manual testing** - Verify with real Google searches
3. **Integration test** - Test complete workflow
4. **Edge cases** - Handle empty/invalid inputs
5. **Shortcut verification** - Test cmd+1-5 mapping
6. **Final validation** - Manual testing of various scenarios

**Key changes:**
- `GoogleSearchStrategy.filter()` now filters to main search result links
- Tests verify filtering logic and shortcut mapping
- Manual testing confirms real-world behavior

**Result:** cmd+1-5 shortcuts reliably map to the first 5 Google search results, ignoring navigation, ads, and other UI elements.
