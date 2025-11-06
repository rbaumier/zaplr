import XCTest
import ApplicationServices
@testable import Zaplr

/// Tests for Google Search keyboard shortcuts (cmd+1-5)
/// Verifies that shortcuts point to main search results with <a><h3> structure
class GoogleSearchShortcutTests: XCTestCase {

    func testHeadingAsFirstChildDetection() throws {
        // This test requires Safari to be open with Google Search results
        // It verifies that hasHeadingAsFirstChild() correctly identifies main result links

        let apps = NSWorkspace.shared.runningApplications
        guard let safari = apps.first(where: { $0.bundleIdentifier == "com.apple.Safari" }) else {
            throw XCTSkip("Safari not running - please open Safari with Google Search page")
        }

        let app = AXUIElementCreateApplication(safari.processIdentifier)

        // Get focused window
        var focusedWindowValue: AnyObject?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focusedWindowValue) == .success,
              let focusedWindow = focusedWindowValue as? AXUIElement else {
            throw XCTSkip("No focused Safari window - please focus Safari with Google Search page")
        }

        // Extract all links
        let links = extractAllLinks(from: focusedWindow)

        print("\n=== Found \(links.count) total links ===")

        // Filter links with heading as first child
        let linksWithHeading = links.filter { $0.hasHeadingAsFirstChild() }

        print("Links with heading as first child: \(linksWithHeading.count)")
        print("\nMain result links:")
        for link in linksWithHeading.prefix(10) {
            print("  - \(link.title.prefix(60))")
        }

        // Expected: At least 8 main results on a typical Google search page
        XCTAssertGreaterThanOrEqual(linksWithHeading.count, 8,
            "Expected at least 8 main search result links with heading as first child, got \(linksWithHeading.count)")

        // Verify these are actually result links (have class zReHs)
        let resultLinks = linksWithHeading.filter { element in
            guard let classes = element.domClassList else { return false }
            return classes.contains("zReHs")
        }

        XCTAssertGreaterThanOrEqual(resultLinks.count, 8,
            "Expected at least 8 links with heading AND class 'zReHs', got \(resultLinks.count)")

        // Print excluded links for debugging
        let excludedLinks = links.filter { !$0.hasHeadingAsFirstChild() }
        print("\nExcluded links (no heading as first child):")
        for link in excludedLinks.prefix(15) {
            print("  - \(link.title.prefix(50))")
        }
    }

    func testGoogleSearchStrategyFiltering() throws {
        // Test that GoogleSearchStrategy correctly filters elements

        let apps = NSWorkspace.shared.runningApplications
        guard let safari = apps.first(where: { $0.bundleIdentifier == "com.apple.Safari" }) else {
            throw XCTSkip("Safari not running")
        }

        let app = AXUIElementCreateApplication(safari.processIdentifier)

        var focusedWindowValue: AnyObject?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focusedWindowValue) == .success,
              let focusedWindow = focusedWindowValue as? AXUIElement else {
            throw XCTSkip("No focused Safari window")
        }

        // Get URL to verify we're on Google Search
        guard let urlString = extractURLFromWindow(focusedWindow),
              urlString.contains("google.com/search") else {
            throw XCTSkip("Not on Google Search page - please open google.com/search?q=test")
        }

        print("\n=== Testing on: \(urlString) ===")

        let links = extractAllLinks(from: focusedWindow)
        let context = FilterContext(app: safari, url: urlString, windowTitle: nil)
        let strategy = GoogleSearchStrategy()

        // Apply strategy filter
        let eligibleLinks = links.filter { strategy.isShortcutEligible($0, context: context) }

        print("Total links: \(links.count)")
        print("Eligible for shortcuts: \(eligibleLinks.count)")

        print("\nEligible links (should be main results):")
        for (index, link) in eligibleLinks.enumerated().prefix(10) {
            print("  [\(index + 1)] \(link.title.prefix(60))")
        }

        // Expected: cmd+1-5 should have at least 5 results
        XCTAssertGreaterThanOrEqual(eligibleLinks.count, 5,
            "Expected at least 5 eligible links for keyboard shortcuts, got \(eligibleLinks.count)")

        // Verify excluded links don't include main results
        let excludedLinks = links.filter { !strategy.isShortcutEligible($0, context: context) }
        print("\nExcluded links (first 10):")
        for link in excludedLinks.prefix(10) {
            print("  - \(link.title.prefix(50))")
        }

        // Excluded should include navigation keywords
        let excludedTitles = excludedLinks.map { $0.title }
        XCTAssertTrue(excludedTitles.contains("Images") || excludedTitles.contains("Videos"),
            "Expected navigation links to be excluded")
    }

    // MARK: - Helper Methods

    private func extractAllLinks(from window: AXUIElement) -> [UIElement] {
        var elements: [UIElement] = []
        extractLinksRecursive(from: window, into: &elements, depth: 0)
        return elements
    }

    private func extractLinksRecursive(from element: AXUIElement, into elements: inout [UIElement], depth: Int) {
        guard depth < 30 else { return }

        var roleValue: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleValue) == .success,
              let role = roleValue as? String else {
            return
        }

        if role == "AXLink" {
            if let uiElement = createUIElementFromAX(element) {
                elements.append(uiElement)
            }
        }

        var childrenValue: AnyObject?
        if AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenValue) == .success,
           let children = childrenValue as? [AXUIElement] {
            for child in children {
                extractLinksRecursive(from: child, into: &elements, depth: depth + 1)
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

    private func getAttribute(_ element: AXUIElement, _ attribute: String) -> AnyObject? {
        var value: AnyObject?
        AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return value
    }

    private func extractURLFromWindow(_ window: AXUIElement) -> String? {
        // Try to get URL from AXDocument attribute
        if let url = getAttribute(window, "AXDocument") as? String {
            return url
        }
        return nil
    }
}
