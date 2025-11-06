# Google Search CMD+1-5 Shortcuts Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Make CMD+1-5 select Google Search result links (links containing H3 headings) instead of first visible elements

**Architecture:** Modify `GoogleSearchStrategy.shortcutStartIndex()` to detect links with heading children using Accessibility API structure inspection

**Current Behavior:** CMD+1-5 select first elements on page (navigation links, etc.)
**Desired Behavior:** CMD+1-5 select main search result links (structure: `<a><h3>Title</h3></a>`)

**Tech Stack:** Swift, macOS Accessibility API, existing ElementFilter system

---

## Task 1: Verify current behavior with real data

**Files:**
- Manual test on Google Search

**Step 1: Open Google Search and trigger overlay**

Action:
1. Open browser to `https://www.google.com/search?q=test`
2. Press hotkey to open Zaplr overlay
3. Note what elements have labels 1-5

Expected: Labels 1-5 are on navigation/filter links (Images, Videos, etc.)

**Step 2: Check debug logs to see element structure**

Run:
```bash
echo "" > /tmp/zaplr-debug.log
# Open overlay on Google Search
tail -100 /tmp/zaplr-debug.log | grep -A 3 "Element:"
```

Look for:
- What roles do elements 0-10 have?
- What are their titles?
- Are main result links visible in the list?

**Step 3: Document current shortcutStartIndex value**

In logs, look for:
```
shortcutStartIndex: X
```

Expected: Should be non-zero (skipping browser chrome), but pointing to wrong element type

---

## Task 2: Add method to detect heading as first child

**Files:**
- Read: `Zaplr/Core/UIElement.swift`
- Modify: `Zaplr/Core/UIElement.swift`

**Step 1: Check AXRole enum has heading**

Read `UIElement.swift` and verify `AXRole` enum:
```swift
enum AXRole: String {
    // ... existing roles ...
    case heading = "AXHeading"  // ← Must exist
}
```

If missing, add it.

**Step 2: Write failing test for hasHeadingAsFirstChild**

Create test file: `Tests/UIElementHeadingDetectionTests.swift`

```swift
import XCTest
@testable import Zaplr

class UIElementHeadingDetectionTests: XCTestCase {

    func testLinkWithHeadingAsFirstChild() {
        // This test requires manual setup:
        // 1. Open Safari to google.com/search?q=test
        // 2. Get first main result link element

        // For now, skip with XCTSkip until we have real element
        throw XCTSkip("Requires manual Google Search page")
    }
}
```

**Step 3: Implement hasHeadingAsFirstChild() method**

In `UIElement.swift`, add method:

```swift
/// Check if this element's first child is a heading
/// Used for Google Search: main result links have structure <a><h3>Title</h3></a>
func hasHeadingAsFirstChild() -> Bool {
    guard let element = axElement else { return false }

    // Get children array
    var children: AnyObject?
    let result = AXUIElementCopyAttributeValue(
        element,
        kAXChildrenAttribute as CFString,
        &children
    )

    guard result == .success,
          let childrenArray = children as? [AXUIElement],
          let firstChild = childrenArray.first else {
        return false
    }

    // Check first child's role
    var roleValue: AnyObject?
    guard AXUIElementCopyAttributeValue(
        firstChild,
        kAXRoleAttribute as CFString,
        &roleValue
    ) == .success,
          let childRole = roleValue as? String else {
        return false
    }

    return childRole == AXRole.heading.rawValue
}
```

**Step 4: Run test to verify it compiles**

Run: `swift build`

Expected: Build succeeds

**Step 5: Commit**

```bash
git add Zaplr/Core/UIElement.swift Tests/UIElementHeadingDetectionTests.swift
git commit -m "feat: add hasHeadingAsFirstChild() method for Google Search detection"
```

---

## Task 3: Update GoogleSearchStrategy to use heading detection

**Files:**
- Read: `Zaplr/Core/ElementFilter.swift` (GoogleSearchStrategy)
- Modify: `Zaplr/Core/ElementFilter.swift`

**Step 1: Read current GoogleSearchStrategy implementation**

Read lines 244-275 in `ElementFilter.swift`

Current logic:
```swift
func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
    // Uses Y/X coordinates to find first link
    for (index, element) in elements.enumerated() {
        if element.hasRole(.link) &&
           element.frame.minY > Constants.googleSearchResultsMinY &&
           element.frame.minX > Constants.googleSearchMainContentMinX &&
           element.frame.minX < Constants.googleSearchMainContentMaxX {
            return index
        }
    }
    return 0
}
```

Problem: This finds ANY link in the content area, not specifically result links with headings.

**Step 2: Write new implementation using heading detection**

Replace `shortcutStartIndex` method:

```swift
func shortcutStartIndex(for elements: [UIElement], context: FilterContext) -> Int {
    // Strategy: Find first link with heading as first child
    // Google Search main results have structure: <a><h3>Title</h3></a>

    for (index, element) in elements.enumerated() {
        // Must be a link
        guard element.hasRole(.link) else { continue }

        // Must have heading as first child
        if element.hasHeadingAsFirstChild() {
            debugLog("🔍 GoogleSearchStrategy: Found first result link at index \(index)")
            debugLog("   Title: '\(element.title.prefix(50))'")
            return index
        }
    }

    debugLog("⚠️ GoogleSearchStrategy: No result link found with heading, falling back to 0")
    return 0
}
```

**Step 3: Build to verify no compilation errors**

Run: `./build.sh`

Expected: Build succeeds

**Step 4: Test manually on Google Search**

1. Clear debug log: `echo "" > /tmp/zaplr-debug.log`
2. Open Google Search: `google.com/search?q=test`
3. Press hotkey to open overlay
4. Check logs:

```bash
grep "GoogleSearchStrategy" /tmp/zaplr-debug.log
```

Expected output:
```
🔍 GoogleSearchStrategy: Found first result link at index X
   Title: 'Speedtest d'Ookla...' (or similar actual result)
```

**Step 5: Verify CMD+1 selects correct element**

1. With overlay open on Google Search
2. Press CMD+1
3. Check logs:

```bash
grep -A 5 "selectElementByNumber(1)" /tmp/zaplr-debug.log | tail -20
```

Expected:
- `shortcutStartIndex: X` (non-zero)
- `Element title: 'Speedtest...'` (actual search result, not "Images" or "Videos")

**Step 6: Visual verification**

With overlay open:
- Label "1" should be on first main search result (blue title link)
- Labels "2-5" should be on subsequent search results
- NOT on navigation links (Images, Videos, News, etc.)

**Step 7: Commit if tests pass**

```bash
git add Zaplr/Core/ElementFilter.swift
git commit -m "feat: Google Search CMD+1-5 now select result links with headings"
```

---

## Task 4: Handle edge cases

**Files:**
- Modify: `Zaplr/Core/ElementFilter.swift` (if needed)

**Step 1: Test with no search results**

Test URL: `https://www.google.com/search?q=asdfasdfasdfasdfasdfasdf`

Expected behavior:
- `shortcutStartIndex` returns 0 (fallback)
- CMD+1 selects first available element
- No crash

**Step 2: Test with Google Images/News tabs**

1. Open `google.com/search?q=test&tbm=isch` (Images)
2. Press hotkey
3. Verify behavior is reasonable

Expected: Falls back gracefully (Images don't have same structure)

**Step 3: Test with long title results**

Verify logging doesn't crash with long titles (using `.prefix(50)`)

**Step 4: Document any issues found**

If edge cases fail, create follow-up tasks in this plan.

---

## Task 5: Remove obsolete coordinate-based constants

**Files:**
- Read: `Zaplr/ZaplrApp.swift` (Constants)
- Modify: `Zaplr/ZaplrApp.swift` (if safe to remove)

**Step 1: Check if constants are still used**

Search for usage:
```bash
grep -r "googleSearchResultsMinY\|googleSearchMainContentMinX\|googleSearchMainContentMaxX" Zaplr/
```

**Step 2: If only used in removed code, delete constants**

In `ZaplrApp.swift`, remove:
```swift
static let googleSearchResultsMinY: CGFloat = 200
static let googleSearchMainContentMinX: CGFloat = 100
static let googleSearchMainContentMaxX: CGFloat = 900
```

**Step 3: Build to verify nothing breaks**

Run: `./build.sh`

**Step 4: Commit if safe**

```bash
git add Zaplr/ZaplrApp.swift
git commit -m "refactor: remove obsolete Google Search coordinate constants"
```

---

## Task 6: Final verification and documentation

**Files:**
- Manual testing

**Step 1: Full test on real Google Search**

1. Search query: "swift programming"
2. Open overlay
3. Verify labels 1-5 are on main result links
4. Press CMD+1 → should click first result and navigate
5. Press CMD+2 → should click second result

**Step 2: Test on different search queries**

Try:
- Short results
- Long results
- Mixed results (videos, images inline)

**Step 3: Verify no regression on other apps**

Quick test:
- Finder: CMD+1 still works
- Regular webpage (not Google): CMD+1 still works

**Step 4: Document in commit message**

Final commit message should explain:
- What: Google Search CMD+1-5 now select main result links
- How: Detects `<a><h3>` structure using hasHeadingAsFirstChild()
- Why: Previous coordinate-based approach was fragile

---

## Execution Handoff

**Plan saved to:** `docs/plans/2025-11-05-google-search-cmd-shortcuts.md`

**Two execution options:**

**1. Subagent-Driven (this session)** - I dispatch fresh subagent per task, review between tasks

**2. Parallel Session (separate)** - Open new session with executing-plans, batch execution

**Which approach?**

**IMPORTANT:** Follow TDD - write/verify tests BEFORE implementing. Use systematic-debugging if anything fails. No guessing!
