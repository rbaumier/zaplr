# Google Search Heading First Child Detection - Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Make cmd+1-5 on Google Search point to links with heading as first child, WITHOUT using CSS classes.

**Architecture:** Test-driven approach - write failing test showing current behavior is wrong, then fix `hasHeadingAsFirstChild()` to make it pass.

**Tech Stack:** Swift, XCTest, Accessibility API

**Current Problem:** `hasHeadingAsFirstChild()` returns `false` for all Google result links even though they have `<a><h3>` structure. The test will prove this.

---

## Task 1: Create Failing Test That Proves Current Bug

**Files:**
- Create: `Tests/HeadingFirstChildTests.swift`

**Step 1: Write test that captures Google Search AX tree**

```swift
import XCTest
import ApplicationServices
@testable import Zaplr

/// Tests for hasHeadingAsFirstChild() detection
/// This test uses REAL accessibility tree structure to verify detection works
class HeadingFirstChildTests: XCTestCase {

    /// Test that hasHeadingAsFirstChild() correctly identifies links with heading as first child
    /// CURRENTLY FAILING - this test documents the bug
    func testGoogleSearchResultLinksDetection() throws {
        // This test requires Safari/Chrome open with Google Search
        // We'll use a mock structure that mimics real Google Search AX tree

        let testCases = createMockGoogleSearchElements()

        var linksWithHeading = 0
        var linksWithoutHeading = 0

        for element in testCases {
            if element.element.hasHeadingAsFirstChild() {
                linksWithHeading += 1
                print("✅ Detected: \(element.name)")
            } else {
                linksWithoutHeading += 1
                if element.shouldHaveHeading {
                    print("❌ MISSED: \(element.name) (should have detected heading)")
                }
            }
        }

        print("\nResults:")
        print("  Links with heading detected: \(linksWithHeading)")
        print("  Links without heading: \(linksWithoutHeading)")

        // Count expected main results (links that SHOULD be detected)
        let expectedMainResults = testCases.filter { $0.shouldHaveHeading }.count

        // ASSERTION: Should detect at least the main result links
        XCTAssertEqual(linksWithHeading, expectedMainResults,
            "Expected to detect \(expectedMainResults) main result links, but only found \(linksWithHeading)")
    }

    // MARK: - Mock Data

    struct TestElement {
        let name: String
        let element: UIElement
        let shouldHaveHeading: Bool  // True if this is a main result link
    }

    func createMockGoogleSearchElements() -> [TestElement] {
        var elements: [TestElement] = []

        // Navigation links (NO heading as first child)
        elements.append(TestElement(
            name: "Skip to main content",
            element: createMockLink(title: "Skip to main content", hasHeadingChild: false),
            shouldHaveHeading: false
        ))

        elements.append(TestElement(
            name: "Images",
            element: createMockLink(title: "Images", hasHeadingChild: false),
            shouldHaveHeading: false
        ))

        // Main result links (YES heading as first child) - these SHOULD be detected
        elements.append(TestElement(
            name: "Speedtest d'Ookla",
            element: createMockLink(title: "Speedtest d'Ookla – le test de vitesse de connexion global", hasHeadingChild: true),
            shouldHaveHeading: true
        ))

        elements.append(TestElement(
            name: "Définitions : test",
            element: createMockLink(title: "Définitions : test - Dictionnaire de français Larousse", hasHeadingChild: true),
            shouldHaveHeading: true
        ))

        elements.append(TestElement(
            name: "Fast.com",
            element: createMockLink(title: "Fast.com: Test de vitesse Internet", hasHeadingChild: true),
            shouldHaveHeading: true
        ))

        // "Translate this page" links (NO heading as first child)
        elements.append(TestElement(
            name: "Translate this page",
            element: createMockLink(title: "Translate this page", hasHeadingChild: false),
            shouldHaveHeading: false
        ))

        return elements
    }

    func createMockLink(title: String, hasHeadingChild: Bool) -> UIElement {
        // Create a mock UIElement that simulates Google Search link structure
        // For now, return a basic element - we'll need to create proper AXUIElement mocks

        // TODO: This needs to create actual AXUIElement with children to test hasHeadingAsFirstChild()
        // Current implementation just returns a basic element which won't work

        return UIElement(
            title: title,
            role: "AXLink",
            frame: CGRect(x: 100, y: 100, width: 200, height: 30),
            isFromMainContent: true
        )
    }
}
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/HeadingFirstChildTests/testGoogleSearchResultLinksDetection`

Expected: FAIL - test shows `hasHeadingAsFirstChild()` doesn't detect any main results

**Step 3: Analyze why test fails**

The test will fail because `createMockLink()` doesn't create proper AXUIElement with children. We need to:
1. Create real AXUIElement mocks with child structure
2. OR test against real browser with Google Search open

**Decision:** We'll test against REAL browser since mocking AXUIElement is complex.

**Step 4: Rewrite test to use real browser**

```swift
func testGoogleSearchResultLinksDetection() throws {
    // Find running browser
    let apps = NSWorkspace.shared.runningApplications
    guard let browser = apps.first(where: {
        $0.bundleIdentifier == "com.apple.Safari" ||
        $0.bundleIdentifier == "com.google.Chrome"
    }) else {
        throw XCTSkip("No browser running - open Safari/Chrome with google.com/search")
    }

    let app = AXUIElementCreateApplication(browser.processIdentifier)

    guard let focusedWindow = getAttribute(app, kAXFocusedWindowAttribute) else {
        throw XCTSkip("No focused window")
    }

    let focusedWindowElement = focusedWindow as! AXUIElement

    // Extract all links
    let links = extractAllLinks(from: focusedWindowElement)

    print("\nTesting \(links.count) links...")

    var detectedMainResults = 0
    var missedMainResults: [String] = []

    for link in links {
        let hasHeading = link.hasHeadingAsFirstChild()
        let title = link.title.prefix(50)

        // Main results typically have long titles and are in main content
        let looksLikeMainResult = link.title.count > 30 &&
                                   !["Images", "Videos", "News", "Skip", "Translate", "All"].contains(where: { link.title.contains($0) })

        if hasHeading {
            detectedMainResults += 1
            print("  ✅ Detected main result: \(title)")
        } else if looksLikeMainResult {
            missedMainResults.append(String(title))
            print("  ❌ MISSED main result: \(title)")
        }
    }

    print("\nResults:")
    print("  Detected main results: \(detectedMainResults)")
    print("  Missed main results: \(missedMainResults.count)")
    if !missedMainResults.isEmpty {
        print("  Missed:")
        for missed in missedMainResults {
            print("    - \(missed)")
        }
    }

    // CRITICAL ASSERTION: Should detect at least 5 main results
    XCTAssertGreaterThanOrEqual(detectedMainResults, 5,
        "Expected at least 5 main results with heading as first child, found \(detectedMainResults). Missed: \(missedMainResults)")
}

// MARK: - Helpers

private func getAttribute(_ element: AXUIElement, _ attribute: String) -> AnyObject? {
    var value: AnyObject?
    AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
    return value
}

private func extractAllLinks(from window: AXUIElement) -> [UIElement] {
    var links: [UIElement] = []
    extractLinksRecursive(from: window, into: &links, depth: 0)
    return links
}

private func extractLinksRecursive(from element: AXUIElement, into links: inout [UIElement], depth: Int) {
    guard depth < 30 else { return }

    guard let role = getAttribute(element, kAXRoleAttribute) as? String else { return }

    if role == "AXLink" {
        if let uiElement = createUIElementFromAX(element) {
            links.append(uiElement)
        }
    }

    if let children = getAttribute(element, kAXChildrenAttribute) as? [AXUIElement] {
        for child in children {
            extractLinksRecursive(from: child, into: &links, depth: depth + 1)
        }
    }
}

private func createUIElementFromAX(_ element: AXUIElement) -> UIElement? {
    guard let role = getAttribute(element, kAXRoleAttribute) as? String else { return nil }

    let title = (getAttribute(element, kAXTitleAttribute) as? String) ??
               (getAttribute(element, kAXValueAttribute) as? String) ?? ""

    guard !title.isEmpty else { return nil }

    var point = CGPoint.zero
    var size = CGSize.zero

    if let position = getAttribute(element, kAXPositionAttribute) {
        AXValueGetValue(position as! AXValue, .cgPoint, &point)
    }
    if let sizeValue = getAttribute(element, kAXSizeAttribute) {
        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
    }

    let domId = getAttribute(element, "AXDOMIdentifier") as? String
    let domClasses = getAttribute(element, "AXDOMClassList") as? [String]

    return UIElement(
        title: title,
        role: role,
        frame: CGRect(origin: point, size: size),
        axElement: element,
        isFromMainContent: true,
        domIdentifier: domId,
        domClassList: domClasses
    )
}
```

**Step 5: Run test to confirm it fails with real data**

Run: `xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/HeadingFirstChildTests/testGoogleSearchResultLinksDetection`

Expected: FAIL showing "Expected at least 5, found 0" or similar

**Step 6: Commit failing test**

```bash
git add Tests/HeadingFirstChildTests.swift
git commit -m "test: add failing test for Google Search heading detection

Proves that hasHeadingAsFirstChild() currently doesn't detect
main result links that have <a><h3> structure."
```

---

## Task 2: Fix hasHeadingAsFirstChild() Implementation

**Files:**
- Modify: `Zaplr/Core/UIElement.swift:111-132`

**Step 1: Add debug logging to understand why it fails**

```swift
func hasHeadingAsFirstChild() -> Bool {
    guard let element = axElement else {
        print("DEBUG: No axElement available")
        return false
    }

    var children: AnyObject?
    let result = AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children)

    print("DEBUG: getAttribute children result = \(result == .success)")

    guard result == .success,
          let childrenArray = children as? [AXUIElement] else {
        print("DEBUG: Failed to get children or empty")
        return false
    }

    print("DEBUG: Found \(childrenArray.count) children")

    guard let firstChild = childrenArray.first else {
        print("DEBUG: No first child")
        return false
    }

    var roleValue: AnyObject?
    guard AXUIElementCopyAttributeValue(firstChild, kAXRoleAttribute as CFString, &roleValue) == .success,
          let childRole = roleValue as? String else {
        print("DEBUG: Failed to get first child role")
        return false
    }

    print("DEBUG: First child role = \(childRole)")

    return childRole == AXRole.heading.rawValue
}
```

**Step 2: Run test with debug output**

Run: `xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/HeadingFirstChildTests/testGoogleSearchResultLinksDetection`

Expected: See debug output showing why detection fails

**Step 3: Analyze debug output and fix root cause**

Based on debug output, identify the issue. Possible causes:
- `axElement` is nil (elements from Rust don't have it)
- Children extraction fails
- Role comparison is wrong

**Step 4: Implement fix based on findings**

```swift
func hasHeadingAsFirstChild() -> Bool {
    guard let element = axElement else {
        // Elements from Rust extraction don't have axElement
        return false
    }

    var children: AnyObject?
    let result = AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children)
    guard result == .success,
          let childrenArray = children as? [AXUIElement],
          !childrenArray.isEmpty else {
        return false
    }

    let firstChild = childrenArray[0]

    var roleValue: AnyObject?
    guard AXUIElementCopyAttributeValue(firstChild, kAXRoleAttribute as CFString, &roleValue) == .success,
          let childRole = roleValue as? String else {
        return false
    }

    return childRole == "AXHeading"
}
```

**Step 5: Run test to verify fix**

Run: `xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/HeadingFirstChildTests/testGoogleSearchResultLinksDetection`

Expected: PASS - detects at least 5 main results

**Step 6: If test still fails, iterate**

If test fails, return to Step 1 with more debug logging. Repeat until test passes.

**Step 7: Remove debug logging**

Remove all `print("DEBUG: ...")` statements added in Step 1.

**Step 8: Run test final time**

Run: `xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/HeadingFirstChildTests/testGoogleSearchResultLinksDetection`

Expected: PASS

**Step 9: Commit fix**

```bash
git add Zaplr/Core/UIElement.swift
git commit -m "fix: make hasHeadingAsFirstChild() detect Google Search results

Fixed detection of links with heading as first child by [explanation of fix].
Test now passes with 5+ main results detected."
```

---

## Task 3: Verify End-to-End Behavior

**Files:**
- None (manual testing)

**Step 1: Build and deploy app**

Run: `./build.sh`

Expected: Build succeeds and app restarts

**Step 2: Test on Google Search**

1. Open browser to google.com/search?q=test
2. Activate Zaplr (Option+Z)
3. Press cmd+1
4. Verify: First main result link is clicked (e.g. "Speedtest d'Ookla")

**Step 3: Test cmd+2 through cmd+5**

Verify each shortcut clicks the corresponding main result.

**Step 4: Check logs**

Run: `tail -50 /tmp/zaplr-debug.log | grep "Main result"`

Expected: See "✅ Main result link" messages for detected links

---

## Success Criteria

- [ ] Test `testGoogleSearchResultLinksDetection` passes
- [ ] Test detects at least 5 main result links on Google Search
- [ ] cmd+1 clicks first main result (not "Skip to main content" or navigation)
- [ ] cmd+2-5 click subsequent main results
- [ ] No CSS classes used in detection logic
- [ ] All tests pass

## Notes

- Detection MUST use `hasHeadingAsFirstChild()` - check first child role is "AXHeading"
- NO fallback to CSS classes (`domClassList`)
- If `axElement` is nil, element cannot be checked (limitation accepted)
- Focus on making test pass, not on perfect extraction coverage
