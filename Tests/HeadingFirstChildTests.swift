import XCTest
import ApplicationServices
@testable import Zaplr

/// Tests for hasHeadingAsFirstChild() detection on real Google Search pages
/// This test MUST fail initially to prove the bug exists
class HeadingFirstChildTests: XCTestCase {

    func testGoogleSearchHeadingDetection() throws {
        // Find running browser
        let apps = NSWorkspace.shared.runningApplications
        guard let browser = apps.first(where: {
            $0.bundleIdentifier == "com.apple.Safari" ||
            $0.bundleIdentifier == "com.google.Chrome" ||
            $0.bundleIdentifier == "net.imput.helium"
        }) else {
            throw XCTSkip("No browser running - open Safari/Chrome/Helium with google.com/search?q=test")
        }

        print("\n=== Testing with \(browser.localizedName ?? "Browser") ===")

        let app = AXUIElementCreateApplication(browser.processIdentifier)

        guard let focusedWindow = getAttribute(app, kAXFocusedWindowAttribute) else {
            throw XCTSkip("No focused window")
        }

        let focusedWindowElement = focusedWindow as! AXUIElement

        // Get URL to verify we're on Google Search
        guard let urlString = extractURL(from: app),
              urlString.contains("google.com/search") || (urlString.contains("google.") && urlString.contains("/search")) else {
            throw XCTSkip("Not on Google Search page - please open google.com/search?q=test")
        }

        print("URL: \(urlString)")

        // Extract all links
        let links = extractAllLinks(from: focusedWindowElement)
        print("\nTotal links found: \(links.count)")

        // Test hasHeadingAsFirstChild() on each link
        var detectedMainResults: [String] = []
        var missedLinks: [String] = []

        for (index, link) in links.enumerated() {
            let hasHeading = link.hasHeadingAsFirstChild()
            let title = String(link.title.prefix(60))

            if hasHeading {
                detectedMainResults.append(title)
                print("  [\(index + 1)] ✅ DETECTED: \(title)")
            } else {
                // Heuristic: main results are long titles, not navigation
                let looksLikeMainResult = link.title.count > 30 &&
                    !["Images", "Videos", "News", "Skip", "Translate", "All", "Sign in"].contains(where: { link.title.contains($0) })

                if looksLikeMainResult {
                    missedLinks.append(title)
                }
            }
        }

        print("\n=== RESULTS ===")
        print("Detected main results: \(detectedMainResults.count)")
        if !detectedMainResults.isEmpty {
            print("Detected:")
            for title in detectedMainResults {
                print("  - \(title)")
            }
        }

        print("\nMissed potential main results: \(missedLinks.count)")
        if !missedLinks.isEmpty {
            print("Missed:")
            for title in missedLinks.prefix(10) {
                print("  - \(title)")
            }
        }

        // CRITICAL ASSERTION: Should detect at least 8 main results
        // Google Search typically has 10 results per page
        XCTAssertGreaterThanOrEqual(detectedMainResults.count, 8,
            """
            Expected at least 8 main results with heading as first child, found \(detectedMainResults.count).
            Missed \(missedLinks.count) potential main results.
            This proves hasHeadingAsFirstChild() is not working correctly.
            """)
    }

    // MARK: - Helpers

    private func getAttribute(_ element: AXUIElement, _ attribute: String) -> AnyObject? {
        var value: AnyObject?
        AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return value
    }

    private func extractURL(from app: AXUIElement) -> String? {
        // Try to get URL from focused window
        guard let focusedWindow = getAttribute(app, kAXFocusedWindowAttribute) as? AXUIElement else {
            return nil
        }

        // Try AXDocument attribute (Safari/Chrome)
        if let url = getAttribute(focusedWindow, "AXDocument") as? String {
            return url
        }

        return nil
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
}
