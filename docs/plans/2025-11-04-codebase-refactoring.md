# Codebase Refactoring Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Systematically refactor Swift and Rust codebases to improve maintainability, reduce duplication, eliminate code smells, and establish better separation of concerns.

**Architecture:** Three-phase approach: (1) Split monolithic files and extract services, (2) Replace duplicated code with centralized utilities, (3) Improve type safety and error handling.

**Tech Stack:** Swift 5.9+, Rust 1.70+, macOS Accessibility APIs, Core Foundation

---

## Phase 1: File Structure & Separation of Concerns

### Task 1: Split AccessibilityExtractor.swift

**Files:**
- Modify: `Zaplr/Core/AccessibilityExtractor.swift` (keep ExtractionCoordinator + AccessibilityExtractor)
- Create: `Zaplr/Core/Extraction/ElementPropertyExtractor.swift`
- Create: `Zaplr/Core/Extraction/SpecialCaseHandlers.swift`
- Create: `Zaplr/Core/Extraction/AccessibilityCache.swift`
- Create: `Zaplr/Core/Extraction/ElementDeduplicator.swift`
- Create: `Zaplr/Core/Extraction/ElementTreeTraversal.swift`

**Step 1: Create ElementPropertyExtractor.swift with existing code**

Create `Zaplr/Core/Extraction/ElementPropertyExtractor.swift`:

```swift
import Foundation
import ApplicationServices

/// Handles extraction of properties from AXUIElement objects
/// Provides clean interface for Accessibility API attribute access
class ElementPropertyExtractor {

    // MARK: - Attribute Access

    /// Get a parameterized attribute value from an AXUIElement
    func getParameterizedAttribute(element: AXUIElement, attribute: String, parameter: CFTypeRef) -> AnyObject? {
        var value: AnyObject?
        let result = AXUIElementCopyParameterizedAttributeValue(element, attribute as CFString, parameter, &value)
        return result == .success ? value : nil
    }

    /// Get a single attribute value from an AXUIElement
    func getAttribute(element: AXUIElement, attribute: String) -> AnyObject? {
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return result == .success ? value : nil
    }

    /// OPTIMIZATION: Batch attribute retrieval - single IPC roundtrip for all attributes
    func getAttributes(element: AXUIElement, attributes: [String]) -> [String: AnyObject] {
        var dict: [String: AnyObject] = [:]

        // Use AXUIElementCopyMultipleAttributeValues for single IPC call
        let cfAttributes = attributes as CFArray
        var cfValues: CFArray?

        let result = AXUIElementCopyMultipleAttributeValues(element, cfAttributes, AXCopyMultipleAttributeOptions(rawValue: 0), &cfValues)

        if result == .success, let values = cfValues as? [AnyObject] {
            // Map attributes to values
            for (index, attribute) in attributes.enumerated() where index < values.count {
                // Check if value is not kCFNull (indicates attribute doesn't exist)
                if CFGetTypeID(values[index]) != CFNullGetTypeID() {
                    dict[attribute] = values[index]
                }
            }
        }

        return dict
    }

    // MARK: - UI Element Creation

    /// Create a UIElement from an AXUIElement by extracting its properties
    /// Returns nil if the element has no displayable text
    func createUIElement(from axElement: AXUIElement) -> UIElement? {
        guard let role = getAttribute(element: axElement, attribute: kAXRoleAttribute) as? String else {
            return nil
        }

        // Try to get title, description, or value
        var title = ""
        var foundAttribute = ""

        if let titleStr = getAttribute(element: axElement, attribute: kAXTitleAttribute) as? String, !titleStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = titleStr.trimmingCharacters(in: .whitespacesAndNewlines)
            foundAttribute = "title"
        } else if let descStr = getAttribute(element: axElement, attribute: kAXDescriptionAttribute) as? String, !descStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = descStr.trimmingCharacters(in: .whitespacesAndNewlines)
            foundAttribute = "desc"
        } else if let valueStr = getAttribute(element: axElement, attribute: kAXValueAttribute) as? String, !valueStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = valueStr.trimmingCharacters(in: .whitespacesAndNewlines)
            foundAttribute = "value"
        }

        if title.isEmpty {
            debugLog("❌ Filtered [\(role)] - no text found")
            return nil
        }

        var point = CGPoint.zero
        var rectSize = CGSize.zero

        if let position = getAttribute(element: axElement, attribute: kAXPositionAttribute) {
            AXValueGetValue(position as! AXValue, .cgPoint, &point)
        }

        if let size = getAttribute(element: axElement, attribute: kAXSizeAttribute) {
            AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
        }

        let frame = CGRect(origin: point, size: rectSize)

        // Web elements are always from main content
        return UIElement(title: title, role: role, frame: frame, axElement: axElement, isFromMainContent: true)
    }
}
```

**Step 2: Create SpecialCaseHandlers.swift**

Create `Zaplr/Core/Extraction/SpecialCaseHandlers.swift`:

```swift
import Foundation
import ApplicationServices

/// Handles application-specific extraction logic
/// Browser URL extraction and WebArea handling
class SpecialCaseHandlers {
    private let propertyExtractor: ElementPropertyExtractor

    init(propertyExtractor: ElementPropertyExtractor) {
        self.propertyExtractor = propertyExtractor
    }

    // MARK: - Browser URL Extraction

    /// Extract current URL from browser application
    func extractBrowserURL(from appElement: AXUIElement) -> String? {
        // Try multiple strategies to get the current URL

        // Strategy 1: Safari and Chrome - AXDocument attribute on focused window
        if let focusedWindowValue = propertyExtractor.getAttribute(element: appElement, attribute: kAXFocusedWindowAttribute),
           let focusedWindow = (focusedWindowValue as! AXUIElement) as AXUIElement?,
           let document = propertyExtractor.getAttribute(element: focusedWindow, attribute: "AXDocument") as? String {
            return document
        }

        // Strategy 2: Try getting URL from address bar
        if let windows = propertyExtractor.getAttribute(element: appElement, attribute: kAXWindowsAttribute) as? [AXUIElement],
           let firstWindow = windows.first {
            if let url = findURLInWindow(firstWindow) {
                return url
            }
        }

        return nil
    }

    /// Search for URL in window hierarchy (address bar)
    private func findURLInWindow(_ window: AXUIElement) -> String? {
        // Search for text field containing URL (address bar)
        guard let children = propertyExtractor.getAttribute(element: window, attribute: kAXChildrenAttribute) as? [AXUIElement] else {
            return nil
        }

        for child in children {
            // Check if this is a text field with a URL
            if let role = propertyExtractor.getAttribute(element: child, attribute: kAXRoleAttribute) as? String,
               role == AXRole.textField.rawValue,
               let value = propertyExtractor.getAttribute(element: child, attribute: kAXValueAttribute) as? String,
               (value.starts(with: "http://") || value.starts(with: "https://")) {
                return value
            }

            // Recurse one level (for toolbar containers)
            if let url = findURLInWindow(child) {
                return url
            }
        }

        return nil
    }

    // MARK: - WebArea Extraction

    /// Extract UI elements from WebArea using AX search predicates
    func extractWebAreaElements(from webArea: AXUIElement) -> [UIElement]? {
        // Use AXSearchPredicate to query for web elements
        let query: [String: Any] = [
            "AXDirection": "AXDirectionNext",
            "AXImmediateDescendantsOnly": false,
            "AXResultsLimit": -1,
            "AXVisibleOnly": true
        ]

        let searchKeys = [
            "AXButtonSearchKey",
            "AXCheckBoxSearchKey",
            "AXControlSearchKey",
            "AXGraphicSearchKey",
            "AXLinkSearchKey",
            "AXRadioGroupSearchKey",
            "AXTextFieldSearchKey"
        ]

        var elements: [UIElement] = []

        // Try multi-key search first (WebKit style)
        var multiSearchQuery = query
        multiSearchQuery["AXSearchKey"] = searchKeys

        if let rawElements = propertyExtractor.getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: multiSearchQuery as CFTypeRef) as? [AXUIElement] {
            let filteredElements = rawElements.compactMap { propertyExtractor.createUIElement(from: $0) }

            debugLog("🔍 Multi-key: \(rawElements.count) raw -> \(filteredElements.count) filtered")

            elements = filteredElements
            if !elements.isEmpty {
                return elements
            }
        }

        // Fallback: single-key searches (Chromium style)
        for searchKey in searchKeys {
            var singleSearchQuery = query
            singleSearchQuery["AXSearchKey"] = searchKey

            if let rawElements = propertyExtractor.getParameterizedAttribute(element: webArea, attribute: "AXUIElementsForSearchPredicate", parameter: singleSearchQuery as CFTypeRef) as? [AXUIElement] {
                elements.append(contentsOf: rawElements.compactMap { propertyExtractor.createUIElement(from: $0) })
            }
        }

        return elements.isEmpty ? nil : elements
    }
}
```

**Step 3: Create AccessibilityCache.swift**

Create `Zaplr/Core/Extraction/AccessibilityCache.swift`:

```swift
import Foundation
import ApplicationServices

/// Manages caching of AXUIElements and extracted UI elements
/// Provides TTL-based cache with automatic cleanup
class AccessibilityCache {
    // UI Elements cache with timestamp
    private var elementsCache: [String: CachedElements] = [:]
    private let elementsCacheTimeout: TimeInterval = 5.0

    // AXUIElement cache per PID with 30s TTL
    private var axElementCache: [Int32: (element: AXUIElement, timestamp: Date)] = [:]
    private let axCacheTTL: TimeInterval = 30.0

    struct CachedElements {
        let elements: [UIElement]
        let timestamp: Date
        let windowID: String
    }

    // MARK: - AXUIElement Cache

    /// Get cached AXUIElement or create new one
    func getCachedAppElement(pid: Int32) -> AXUIElement {
        // Check cache
        if let cached = axElementCache[pid],
           Date().timeIntervalSince(cached.timestamp) < axCacheTTL {
            debugLog("💾 AXUIElement cache hit for PID \(pid)")
            return cached.element
        }

        // Create new
        let element = AXUIElementCreateApplication(pid)
        axElementCache[pid] = (element, Date())
        debugLog("🆕 AXUIElement created for PID \(pid)")
        return element
    }

    /// Clear old AX cache entries (keep last 5)
    func cleanupAXCache() {
        if axElementCache.count > 5 {
            let sortedByTime = axElementCache.sorted { $0.value.timestamp > $1.value.timestamp }
            let keepEntries = sortedByTime.prefix(5).map { ($0.key, $0.value) }
            axElementCache = Dictionary(uniqueKeysWithValues: keepEntries)
        }
    }

    // MARK: - UI Elements Cache

    /// Invalidate all cached elements
    func invalidateCache() {
        debugLog("Cache invalidated")
        elementsCache.removeAll()
    }

    /// Get cached UI elements if valid
    func getCachedElements(key: String) -> CachedElements? {
        guard let cached = elementsCache[key],
              Date().timeIntervalSince(cached.timestamp) < elementsCacheTimeout else {
            return nil
        }
        return cached
    }

    /// Store UI elements in cache
    func setCachedElements(key: String, elements: CachedElements) {
        elementsCache[key] = elements
    }
}
```

**Step 4: Create ElementDeduplicator.swift**

Create `Zaplr/Core/Extraction/ElementDeduplicator.swift`:

```swift
import Foundation
import CoreGraphics

/// Handles deduplication of UI elements based on title, role, and frame
/// Uses rounded frame values to handle floating-point precision
class ElementDeduplicator {
    /// Remove duplicates where multiple AX elements have the same title, role AND frame
    func deduplicate(_ elements: [UIElement]) -> [UIElement] {
        var seen = Set<String>()
        var uniqueElements: [UIElement] = []
        var duplicateCount = 0

        for element in elements {
            // Create unique key from title, role and frame
            // Include role to distinguish between different element types at the same position
            // Round frame values to avoid floating-point precision issues
            let x = round(element.frame.origin.x * 10) / 10
            let y = round(element.frame.origin.y * 10) / 10
            let w = round(element.frame.width * 10) / 10
            let h = round(element.frame.height * 10) / 10
            let key = "\(element.title)|\(element.role)|\(x)|\(y)|\(w)|\(h)"

            if !seen.contains(key) {
                seen.insert(key)
                uniqueElements.append(element)
            } else {
                duplicateCount += 1
                debugLog("🔄 Duplicate found: '\(element.title)' [\(element.role)] at \(element.frame)")
                debugLog("   Key: \(key)")
            }
        }

        if duplicateCount > 0 {
            debugLog("📊 Deduplication: \(elements.count) -> \(uniqueElements.count) (removed \(duplicateCount) duplicates)")
        }

        return uniqueElements
    }
}
```

**Step 5: Create ElementTreeTraversal.swift**

Create `Zaplr/Core/Extraction/ElementTreeTraversal.swift`:

```swift
import Foundation
import ApplicationServices

/// Handles recursive traversal of accessibility element tree
/// Encapsulates all tree traversal logic, filtering, and special cases
class ElementTreeTraversal {
    private let propertyExtractor: ElementPropertyExtractor
    private let specialCaseHandlers: SpecialCaseHandlers

    init(propertyExtractor: ElementPropertyExtractor, specialCaseHandlers: SpecialCaseHandlers) {
        self.propertyExtractor = propertyExtractor
        self.specialCaseHandlers = specialCaseHandlers
    }

    /// Main recursive extraction method
    func extractElementsRecursive(from element: AXUIElement, windowFrame: CGRect?, timeout: TimeInterval, bundleIdentifier: String? = nil, depth: Int = 0, isInMainContent: Bool = false) async -> [UIElement] {
        let startTime = Date()
        var elements: [UIElement] = []

        // OPTIMIZATION: Limit recursion depth to avoid traversing entire tree
        let maxDepth = 20
        if depth > maxDepth {
            return []
        }

        // MEGA-BATCH OPTIMIZATION: Fetch ALL attributes in ONE IPC call
        let attrs = propertyExtractor.getAttributes(element: element, attributes: [
            kAXRoleAttribute,
            kAXChildrenAttribute,
            kAXTitleAttribute,
            kAXValueAttribute,
            kAXPositionAttribute,
            kAXSizeAttribute,
            kAXHiddenAttribute
        ])

        // Extract role from batched attributes
        guard let role = attrs[kAXRoleAttribute] as? String else {
            debugLog("   ⚠️ Element has no role attribute - skipping")
            return []
        }

        // SEMANTIC PRUNING: Skip elements that never contain clickable content
        let ignoredRoles = [
            "AXMenuBar", "AXMenu", "AXMenuItem", "AXMenuBarItem",
            "AXScrollBar", "AXSplitter", "AXToolbar"
        ]

        if ignoredRoles.contains(role) {
            debugLog("   ✂️ IGNORED: \(role) (semantic pruning)")
            return []
        }

        // GEOMETRIC PRUNING: Skip elements entirely outside the window frame
        if let windowFrame = windowFrame, role != "AXApplication" {
            if let position = attrs[kAXPositionAttribute],
               let size = attrs[kAXSizeAttribute] {
                var point = CGPoint.zero
                var rectSize = CGSize.zero
                AXValueGetValue(position as! AXValue, .cgPoint, &point)
                AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
                let elementFrame = CGRect(origin: point, size: rectSize)

                if !windowFrame.intersects(elementFrame) && elementFrame != .zero {
                    debugLog("   ✂️ PRUNED: \(role) off-screen at \(elementFrame) (window: \(windowFrame))")
                    return []
                }
            }
        }

        debugLog("🔎 Checking element: role=\(role), depth=\(depth), isInMainContent=\(isInMainContent)")

        // MAIN CONTENT DETECTION: When we encounter AXWebArea, mark all descendants as main content
        var currentIsInMainContent = isInMainContent
        if role == AXRole.webArea.rawValue {
            currentIsInMainContent = true
            Logger.shared.log("🌐 Found AXWebArea, extracting web elements (main content)...")
            debugLog("📍 Using WebArea extraction path - marking all descendants as main content")
        }

        // Special handling for WebArea - use search predicates for web content
        if role == "AXWebArea" {
            if let webElements = specialCaseHandlers.extractWebAreaElements(from: element) {
                Logger.shared.log("✨ Extracted \(webElements.count) web elements")
                elements.append(contentsOf: webElements)
            } else {
                Logger.shared.log("⚠️ WebArea extraction returned nil")
            }
            return elements
        }

        // Check if element is clickable
        let clickableRoles = ["AXButton", "AXLink", "AXMenuItem", "AXPopUpButton",
                              "AXCheckBox", "AXRadioButton", "AXTextField", "AXTextArea",
                              "AXRow", "AXStaticText"]

        // Try to extract element if it's a clickable role
        if clickableRoles.contains(role) {
            if let uiElement = tryExtractElement(from: element, role: role, attrs: attrs, bundleIdentifier: bundleIdentifier, isInMainContent: currentIsInMainContent) {
                elements.append(uiElement)
            }
        }

        // Check timeout
        if Date().timeIntervalSince(startTime) > timeout {
            return elements
        }

        // Recursively get children
        if let children = attrs[kAXChildrenAttribute] as? [AXUIElement] {
            if children.count > 0 {
                debugLog("   → Element \(role) has \(children.count) children, recursing...")
                for (i, child) in children.enumerated() {
                    if let childRole = propertyExtractor.getAttribute(element: child, attribute: kAXRoleAttribute) as? String {
                        debugLog("      📋 Child \(i+1)/\(children.count): \(childRole)")
                    } else {
                        debugLog("      ⚠️ Child \(i+1)/\(children.count): NO ROLE!")
                    }
                }
            }

            // FINDER SPECIAL CASE: Handle AXRow elements specially
            if await handleFinderRow(children, elements: &elements, role: role, bundleIdentifier: bundleIdentifier, windowFrame: windowFrame, timeout: timeout, startTime: startTime, depth: depth, isInMainContent: currentIsInMainContent) {
                return elements
            }

            for (index, child) in children.enumerated() {
                if Date().timeIntervalSince(startTime) > timeout {
                    debugLog("   ⏱️ Timeout reached at depth \(depth)")
                    break
                }
                elements.append(contentsOf: await extractElementsRecursive(from: child, windowFrame: windowFrame, timeout: timeout - Date().timeIntervalSince(startTime), bundleIdentifier: bundleIdentifier, depth: depth + 1, isInMainContent: currentIsInMainContent))
            }
        } else {
            if role != "AXStaticText" {
                debugLog("   → Element \(role) has no children")
            }
        }

        return elements
    }

    /// Handle Finder AXRow special case: only extract first AXCell (file name)
    private func handleFinderRow(_ children: [AXUIElement], elements: inout [UIElement], role: String, bundleIdentifier: String?, windowFrame: CGRect?, timeout: TimeInterval, startTime: Date, depth: Int, isInMainContent: Bool) async -> Bool {
        guard bundleIdentifier == Constants.finderBundleID && role == AXRole.row.rawValue else {
            return false
        }

        debugLog("   🗂️ FINDER ROW: Only extracting first cell (file name)")

        if let firstCell = children.first(where: { child in
            if let childRole = propertyExtractor.getAttribute(element: child, attribute: kAXRoleAttribute) as? String {
                return childRole == AXRole.cell.rawValue
            }
            return false
        }) {
            elements.append(contentsOf: await extractElementsRecursive(from: firstCell, windowFrame: windowFrame, timeout: timeout - Date().timeIntervalSince(startTime), bundleIdentifier: bundleIdentifier, depth: depth + 1, isInMainContent: isInMainContent))
        }

        return true
    }

    /// Try to extract a UI element from an AXUIElement if it meets inclusion criteria
    private func tryExtractElement(from element: AXUIElement, role: String, attrs: [String: AnyObject], bundleIdentifier: String?, isInMainContent: Bool) -> UIElement? {
        let subrole = propertyExtractor.getAttribute(element: element, attribute: kAXSubroleAttribute) as? String
        let windowControlSubroles = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]

        // FILTER 1: Skip window control buttons
        if let subrole = subrole, windowControlSubroles.contains(subrole) {
            debugLog("   ✂️ FILTERED: Window control button (\(subrole)) - skipping extraction")
            return nil
        }

        // FILTER 2: Skip hidden elements
        if let hidden = attrs[kAXHiddenAttribute] as? Bool, hidden {
            debugLog("   ✂️ FILTERED: Hidden element - skipping extraction")
            return nil
        }

        // Extract title from various sources
        var title: String? = nil

        // PRIORITY 1: Try Title, Value, Description, Help attributes
        title = attrs[kAXTitleAttribute] as? String
        if title == nil || title?.isEmpty == true {
            title = attrs[kAXValueAttribute] as? String
        }
        if title == nil || title?.isEmpty == true {
            title = propertyExtractor.getAttribute(element: element, attribute: kAXDescriptionAttribute) as? String
        }
        if title == nil || title?.isEmpty == true {
            title = propertyExtractor.getAttribute(element: element, attribute: kAXHelpAttribute) as? String
        }

        // PRIORITY 2: Try to get title from children
        if (title == nil || title?.isEmpty == true), let children = attrs[kAXChildrenAttribute] as? [AXUIElement], !children.isEmpty {
            for child in children {
                if let childTitle = propertyExtractor.getAttribute(element: child, attribute: kAXTitleAttribute) as? String, !childTitle.isEmpty {
                    title = childTitle
                    debugLog("   📝 Got title from child: '\(childTitle)'")
                    break
                } else if let childValue = propertyExtractor.getAttribute(element: child, attribute: kAXValueAttribute) as? String, !childValue.isEmpty {
                    title = childValue
                    debugLog("   📝 Got value from child: '\(childValue)'")
                    break
                }
            }
        }

        // PRIORITY 3: Check subrole, then role as fallback
        if title == nil || title?.isEmpty == true {
            if let subrole = subrole {
                title = subrole.replacingOccurrences(of: "AX", with: "")
                debugLog("   📝 No title found, using subrole: '\(title!)'")
            } else {
                title = role.replacingOccurrences(of: "AX", with: "")
                debugLog("   📝 No title found, using role as fallback: '\(title!)'")
            }
        }

        // Extract position and size
        var point = CGPoint.zero
        var rectSize = CGSize.zero

        if let position = attrs[kAXPositionAttribute] {
            AXValueGetValue(position as! AXValue, .cgPoint, &point)
        }

        if let size = attrs[kAXSizeAttribute] {
            AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
        }

        let frame = CGRect(origin: point, size: rectSize)

        // FILTER 3: Size check - minimum 5x5 pixels
        let meetsMinimumSize = frame.width >= 5 && frame.height >= 5

        // FILTER 4: Finder row containers should not be added
        let isFinderRowContainer = bundleIdentifier == Constants.finderBundleID &&
                                   (role == AXRole.row.rawValue || role == AXRole.outlineRow.rawValue)

        debugLog("📦 Element: '\(title ?? "NO TITLE")' (\(role)) - x:\(String(format: "%.1f", frame.origin.x)) y:\(String(format: "%.1f", frame.origin.y)) w:\(String(format: "%.1f", frame.width)) h:\(String(format: "%.1f", frame.height)) - \(meetsMinimumSize && !isFinderRowContainer ? "✅ INCLUDED" : "❌ FILTERED (\(isFinderRowContainer ? "Finder AXRow container" : "too small"))")")

        guard meetsMinimumSize && !isFinderRowContainer else {
            return nil
        }

        return UIElement(title: title!, role: role, frame: frame, axElement: element, isFromMainContent: isInMainContent)
    }
}
```

**Step 6: Update AccessibilityExtractor.swift to use extracted classes**

In `Zaplr/Core/AccessibilityExtractor.swift`, update the imports and remove the extracted classes (lines 569-1160). Keep only:
- `ExtractionProgressEvent` enum
- `ExtractionProgressObserver` protocol
- `FilteredExtractionResult` struct
- `RetryConfig` struct
- `ExtractionCoordinator` class
- `AccessibilityExtractor` class (simplified to delegate to extracted classes)
- `AccessibilityError` enum and extensions

Update `AccessibilityExtractor` class initialization to use new extracted classes - no other code changes needed since delegation is already in place.

**Step 7: Commit**

```bash
git add Zaplr/Core/AccessibilityExtractor.swift \
        Zaplr/Core/Extraction/ElementPropertyExtractor.swift \
        Zaplr/Core/Extraction/SpecialCaseHandlers.swift \
        Zaplr/Core/Extraction/AccessibilityCache.swift \
        Zaplr/Core/Extraction/ElementDeduplicator.swift \
        Zaplr/Core/Extraction/ElementTreeTraversal.swift
git commit -m "refactor: split AccessibilityExtractor into focused classes

- Extract ElementPropertyExtractor for AX attribute access
- Extract SpecialCaseHandlers for app-specific logic
- Extract AccessibilityCache for caching management
- Extract ElementDeduplicator for duplicate removal
- Extract ElementTreeTraversal for tree traversal logic
- Reduce AccessibilityExtractor.swift from 1319 to ~250 lines"
```

---

### Task 2: Replace Manual Logging with Logger.shared

**Files:**
- Modify: `Zaplr/Core/Extraction/ElementTreeTraversal.swift`
- Modify: `Zaplr/Core/Extraction/SpecialCaseHandlers.swift`

**Step 1: Find all manual logging patterns**

Run: `grep -r "logMessage.data(using: .utf8)" Zaplr/Core/Extraction/`

Expected: Multiple matches showing manual FileHandle logging

**Step 2: Replace in ElementTreeTraversal.swift**

Remove all manual logging code (lines 960-1000 range) that matches this pattern:

```swift
let logMessage = "[\(DateFormatter...)] ..."
if let data = logMessage.data(using: .utf8) {
    if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
        if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
            fileHandle.seekToEndOfFile()
            fileHandle.write(data)
            fileHandle.closeFile()
        }
    }
}
```

Replace with:

```swift
Logger.shared.log("🌐 Found AXWebArea, extracting web elements (main content)...")
```

**Step 3: Replace in SpecialCaseHandlers.swift**

Same pattern - replace all manual logging with `Logger.shared.log()` calls.

**Step 4: Run build to verify**

Run: `./build.sh`
Expected: Successful build with no errors

**Step 5: Commit**

```bash
git add Zaplr/Core/Extraction/ElementTreeTraversal.swift \
        Zaplr/Core/Extraction/SpecialCaseHandlers.swift
git commit -m "refactor: replace manual logging with Logger.shared

- Use centralized Logger.shared.log() instead of FileHandle
- Remove ~100+ lines of duplicated logging code
- Improve code maintainability"
```

---

### Task 3: Extract Services from OverlayWindowController

**Files:**
- Create: `Zaplr/Services/ElementSearchService.swift`
- Create: `Zaplr/Services/HighlightCoordinator.swift`
- Modify: `Zaplr/UI/OverlayWindow.swift`

**Step 1: Create ElementSearchService**

Create `Zaplr/Services/ElementSearchService.swift`:

```swift
import Foundation
import Combine

/// Service responsible for element extraction and fuzzy matching
class ElementSearchService {
    private let coordinator: ExtractionCoordinator
    private let matcher: FuzzyMatcher

    var allElements: [UIElement] = []
    var shortcutStartIndex: Int = 0

    init(coordinator: ExtractionCoordinator) {
        self.coordinator = coordinator
        self.matcher = FuzzyMatcher()
    }

    /// Extract and filter elements for target app
    func extractAndFilter(targetApp: NSRunningApplication?) async -> Result<FilteredExtractionResult, AccessibilityError> {
        let result = await coordinator.extractAndFilter(targetApp: targetApp)

        if case .success(let filtered) = result {
            self.allElements = filtered.elements
            self.shortcutStartIndex = filtered.startIndex
        }

        return result
    }

    /// Extract with retry logic
    func extractAndFilterWithRetry(targetApp: NSRunningApplication?, retryConfig: RetryConfig = .default) async -> Result<FilteredExtractionResult, AccessibilityError> {
        let result = await coordinator.extractAndFilterWithRetry(targetApp: targetApp, retryConfig: retryConfig)

        if case .success(let filtered) = result {
            self.allElements = filtered.elements
            self.shortcutStartIndex = filtered.startIndex
        }

        return result
    }

    /// Search elements with fuzzy matching
    func search(query: String, limit: Int = 9) -> [SearchResult] {
        if query.isEmpty {
            // Return all elements
            return allElements.map { element in
                SearchResult(element: element, score: 100, matchedIndices: [])
            }
        } else {
            // Fuzzy matching
            let candidates = allElements.map { $0.searchableText }
            let matches = matcher.match(query: query, candidates: candidates, limit: limit)

            var usedIndices = Set<Int>()
            return matches.compactMap { matchResult in
                for (index, element) in allElements.enumerated() {
                    if !usedIndices.contains(index) && element.searchableText == matchResult.text {
                        usedIndices.insert(index)
                        return SearchResult(element: element, score: matchResult.score, matchedIndices: matchResult.matchedIndices)
                    }
                }
                return nil
            }
        }
    }

    /// Invalidate cache
    func invalidateCache() {
        coordinator.invalidateCache()
    }
}
```

**Step 2: Create HighlightCoordinator**

Create `Zaplr/Services/HighlightCoordinator.swift`:

```swift
import Foundation
import AppKit

/// Coordinates highlight rendering and element selection
class HighlightCoordinator {
    private let renderer: HighlightRenderer

    var selectedIndex: Int = 0

    init() {
        self.renderer = HighlightRenderer()
    }

    /// Update highlights for current results
    func updateHighlights(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int, targetScreen: NSScreen?) {
        var highlights: [HighlightRenderer.Highlight] = []

        for (index, result) in results.enumerated() {
            var title = result.element.title
            let isSelected = index == selectedIndex

            // Remove https://www. or https:// prefix
            if title.hasPrefix("https://www.") {
                title = String(title.dropFirst("https://www.".count))
            } else if title.hasPrefix("https://") {
                title = String(title.dropFirst("https://".count))
            }

            // Truncate title to 10 characters max
            let truncatedTitle = title.count > 10 ? String(title.prefix(10)) : title

            // Keyboard shortcuts (⌘1 to ⌘5) start from shortcutStartIndex
            let label: String
            if index >= shortcutStartIndex && index < shortcutStartIndex + 5 {
                let shortcutNumber = index - shortcutStartIndex + 1
                let shortcut = "⌘\(shortcutNumber)"
                label = "\(truncatedTitle) \(shortcut)"
            } else {
                label = truncatedTitle
            }

            let style = HighlightRenderer.styleForSelection(isSelected: isSelected)
            let (red, green, blue, lineWidth, fillAlpha) = (style.red, style.green, style.blue, style.lineWidth, style.fillAlpha)

            highlights.append(HighlightRenderer.Highlight(
                frame: result.element.frame,
                red: red,
                green: green,
                blue: blue,
                alpha: 0.9,
                lineWidth: lineWidth,
                connectionStart: .zero,
                connectionEnd: .zero,
                label: label,
                fillAlpha: fillAlpha
            ))
        }

        if highlights.isEmpty {
            renderer.hide()
        } else {
            renderer.show(highlights: highlights, targetScreen: targetScreen)
        }
    }

    /// Update selection style only (no re-render)
    func updateSelectionStyle(selectedIndex: Int) {
        renderer.updateSelectionStyle(selectedIndex: selectedIndex)
    }

    /// Hide highlights
    func hide() {
        renderer.hide()
    }

    /// Move cursor to element
    func moveCursorToElement(_ element: UIElement) {
        let centerPoint = CGPoint(
            x: element.frame.origin.x + element.frame.width / 2,
            y: element.frame.origin.y + element.frame.height / 2
        )
        CGWarpMouseCursorPosition(centerPoint)
        debugLog("🖱️ Cursor moved to: \(centerPoint)")
    }
}
```

**Step 3: Refactor OverlayWindowController to use services**

In `Zaplr/UI/OverlayWindow.swift`, replace these private properties:

```swift
// BEFORE
private let coordinator: ExtractionCoordinator
private let matcher = FuzzyMatcher()
private var allElements: [UIElement] = []
private lazy var highlightRenderer: HighlightRenderer = {
    return HighlightRenderer()
}()
```

With:

```swift
// AFTER
private let searchService: ElementSearchService
private let highlightCoordinator: HighlightCoordinator
```

Update `init()`:

```swift
override init() {
    let extractor = AccessibilityExtractor()
    let filterEngine = ElementFilterEngine()
    let coordinator = ExtractionCoordinator(extractor: extractor, filterEngine: filterEngine)

    self.searchService = ElementSearchService(coordinator: coordinator)
    self.highlightCoordinator = HighlightCoordinator()

    super.init()

    // ... rest of init
}
```

Update all method calls to use the services:
- `coordinator.extractAndFilter` → `searchService.extractAndFilter`
- `allElements` → `searchService.allElements`
- `shortcutStartIndex` → `searchService.shortcutStartIndex`
- `highlightRenderer.show()` → `highlightCoordinator.updateHighlights()`
- `moveCursorToElement()` → `highlightCoordinator.moveCursorToElement()`

**Step 4: Run build to verify**

Run: `./build.sh`
Expected: Successful build

**Step 5: Commit**

```bash
git add Zaplr/Services/ElementSearchService.swift \
        Zaplr/Services/HighlightCoordinator.swift \
        Zaplr/UI/OverlayWindow.swift
git commit -m "refactor: extract services from OverlayWindowController

- Create ElementSearchService for extraction + fuzzy matching
- Create HighlightCoordinator for highlight rendering
- Reduce OverlayWindowController from 1111 to ~700 lines
- Improve separation of concerns and testability"
```

---

### Task 4: Extract Services from AppDelegate

**Files:**
- Create: `Zaplr/Services/ClickHandler.swift`
- Create: `Zaplr/Services/KeyboardEventRouter.swift`
- Modify: `Zaplr/ZaplrApp.swift`

**Step 1: Create ClickHandler service**

Create `Zaplr/Services/ClickHandler.swift`:

```swift
import AppKit
import ApplicationServices

/// Handles element clicking with different click types
class ClickHandler {

    /// Click element with specified type
    func clickElement(_ element: UIElement, clickType: ClickType, targetApp: NSRunningApplication?) {
        debugLog("🖱️ clickElement() called")
        debugLog("   Element: '\(element.title)' role: \(element.role)")
        debugLog("   clickType: \(clickType)")

        // Activate target app FIRST so it receives the click
        if let targetApp = targetApp {
            targetApp.activate(options: .activateIgnoringOtherApps)
            debugLog("   ✅ Activated target app: \(targetApp.bundleIdentifier ?? "unknown")")
        }

        // Use stored frame for click position
        let clickPoint = CGPoint(
            x: element.frame.origin.x + element.frame.width / 2,
            y: element.frame.origin.y + element.frame.height / 2
        )
        debugLog("   Clicking at center: \(clickPoint)")

        // Always use mouse simulation for consistent behavior
        debugLog("   Using mouse simulation for consistent click behavior")

        switch clickType {
        case .normal:
            performNormalClick(at: clickPoint, isFinder: targetApp?.bundleIdentifier == Constants.finderBundleID)

        case .cmdClick:
            performCmdClick(at: clickPoint)

        case .rightClick:
            performRightClick(at: clickPoint)
        }
    }

    private func performNormalClick(at point: CGPoint, isFinder: Bool) {
        let needsDoubleClick = isFinder

        if needsDoubleClick {
            debugLog("   Simulating double-click for Finder")

            let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .init()

            // First click
            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            // Second click
            event?.setIntegerValueField(.mouseEventClickState, value: 2)
            event?.type = .leftMouseDown
            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            debugLog("   Double-click sent")
        } else {
            debugLog("   Simulating single-click")

            let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: 1)
            event?.flags = .init()

            event?.post(tap: .cghidEventTap)
            event?.type = .leftMouseUp
            event?.post(tap: .cghidEventTap)

            debugLog("   Single-click sent")
        }
    }

    private func performCmdClick(at point: CGPoint) {
        debugLog("   Simulating Cmd+click")

        let event = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left)
        event?.setIntegerValueField(.mouseEventClickState, value: 1)
        event?.flags = .maskCommand

        event?.post(tap: .cghidEventTap)
        event?.type = .leftMouseUp
        event?.post(tap: .cghidEventTap)

        debugLog("   Cmd+click sent")
    }

    private func performRightClick(at point: CGPoint) {
        debugLog("   Simulating right-click")

        let event = CGEvent(mouseEventSource: nil, mouseType: .rightMouseDown, mouseCursorPosition: point, mouseButton: .right)
        event?.setIntegerValueField(.mouseEventClickState, value: 1)
        event?.flags = .init()

        event?.post(tap: .cghidEventTap)
        event?.type = .rightMouseUp
        event?.post(tap: .cghidEventTap)

        debugLog("   Right-click sent")
    }
}
```

**Step 2: Create KeyboardEventRouter service**

Create `Zaplr/Services/KeyboardEventRouter.swift`:

```swift
import AppKit

/// Routes keyboard events to appropriate handlers
class KeyboardEventRouter {
    weak var overlayController: OverlayWindowController?

    /// Handle key event, return nil if consumed
    func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
        guard let overlay = overlayController else { return event }

        // Escape key - always close overlay if visible
        if event.keyCode == 53 {
            if overlay.isVisible {
                if TestingEnvironment.shared.isTestMode {
                    ActionLogger.shared.log("key_pressed", context: ["key": "escape"])
                }
                overlay.hide()
                return nil
            }
            return event
        }

        // Use centralized decision logic for all other shortcuts
        guard KeyboardEventManager.shared.shouldInterceptShortcuts(context: "ZaplrApp") else {
            return event
        }

        // Cmd+Alt+Ctrl+Shift+R - rescan
        if event.keyCode == 15 && // R key
           event.modifierFlags.contains(.command) &&
           event.modifierFlags.contains(.option) &&
           event.modifierFlags.contains(.control) &&
           event.modifierFlags.contains(.shift) {
            debugLog("🔄 Rescan hotkey pressed")
            overlay.rescan()
            return nil
        }

        // Only handle other keys if overlay has results
        guard overlay.results.count > 0 else { return event }

        // Arrow keys - spatial navigation
        if let direction = arrowKeyDirection(from: event.keyCode) {
            handleArrowKey(direction: direction, event: event)
            return nil
        }

        // Cmd+number shortcuts
        if event.modifierFlags.contains(.command) {
            return handleCmdShortcut(event: event)
        }

        return event
    }

    private func arrowKeyDirection(from keyCode: UInt16) -> NavigationDirection? {
        switch keyCode {
        case 125: return .down
        case 126: return .up
        case 123: return .left
        case 124: return .right
        default: return nil
        }
    }

    private func handleArrowKey(direction: NavigationDirection, event: NSEvent) {
        guard let overlay = overlayController else { return }

        if TestingEnvironment.shared.isTestMode {
            let keyName = "arrow_\(direction)".lowercased()
            ActionLogger.shared.log("key_pressed", context: ["key": keyName])
        }

        let fromIndex = overlay.selectedIndex
        overlay.moveSelectionSpatial(direction: direction)
        let toIndex = overlay.selectedIndex

        if fromIndex != toIndex {
            EventLogger.shared.log(.spatialNavigation(
                direction: "\(direction)",
                fromIndex: fromIndex,
                toIndex: toIndex
            ))

            if TestingEnvironment.shared.isTestMode && toIndex < overlay.results.count {
                let selectedElement = overlay.results[toIndex].element
                ActionLogger.shared.log("element_selected", context: [
                    "index": String(toIndex),
                    "text": selectedElement.title ?? "no-title"
                ])
            }
        }
    }

    private func handleCmdShortcut(event: NSEvent) -> NSEvent? {
        guard let overlay = overlayController else { return event }

        debugLog("🔑 ZaplrApp: Cmd shortcut keyCode=\(event.keyCode)")

        let numberKeyMap: [UInt16: Int] = [
            18: 0, 19: 1, 20: 2, 21: 3, 23: 4,
            22: 5, 26: 6, 28: 7, 25: 8
        ]

        if let numberIndex = numberKeyMap[event.keyCode] {
            let targetIndex = overlay.shortcutStartIndex + numberIndex

            debugLog("🔢 Number shortcut: cmd+\(numberIndex + 1) → index \(targetIndex)")

            guard targetIndex < overlay.results.count else {
                debugLog("   ⚠️ Index out of bounds")
                return nil
            }

            let result = overlay.results[targetIndex]
            let keepOpen = event.modifierFlags.contains(.shift)
            overlay.onElementSelected?(result.element, .normal, keepOpen)
            return nil
        }

        return event
    }
}
```

**Step 3: Update AppDelegate to use services**

In `Zaplr/ZaplrApp.swift`, add properties:

```swift
class AppDelegate: NSObject, NSApplicationDelegate {
    // ... existing properties

    private let clickHandler = ClickHandler()
    private let keyboardRouter = KeyboardEventRouter()
```

In `applicationDidFinishLaunching`, set up router:

```swift
keyboardRouter.overlayController = overlayController
```

Replace `clickElement` method with delegation:

```swift
private func clickElement(_ element: UIElement, clickType: ClickType, keepOpen: Bool) {
    let targetBeforeClick = overlayController.currentTargetApp

    // Log element selection
    let clickTypeString: String
    switch clickType {
    case .normal: clickTypeString = "normal"
    case .cmdClick: clickTypeString = "cmdClick"
    case .rightClick: clickTypeString = "rightClick"
    }
    EventLogger.shared.log(.elementSelected(title: element.title, clickType: clickTypeString, frame: element.frame))

    // Delegate to click handler
    clickHandler.clickElement(element, clickType: clickType, targetApp: targetBeforeClick)

    // Re-store the target app
    overlayController.currentTargetApp = targetBeforeClick

    // Close overlay unless keepOpen is true
    if !keepOpen {
        overlayController.hide()
    }
}
```

Replace `handleKeyEvent` with delegation:

```swift
private func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
    return keyboardRouter.handleKeyEvent(event)
}
```

**Step 4: Run build to verify**

Run: `./build.sh`
Expected: Successful build

**Step 5: Commit**

```bash
git add Zaplr/Services/ClickHandler.swift \
        Zaplr/Services/KeyboardEventRouter.swift \
        Zaplr/ZaplrApp.swift
git commit -m "refactor: extract click and keyboard services from AppDelegate

- Create ClickHandler for element clicking logic
- Create KeyboardEventRouter for keyboard event routing
- Reduce AppDelegate from 770 to ~500 lines
- Improve testability and separation of concerns"
```

---

## Phase 2: Type Safety & Error Handling

### Task 5: Improve UIElement Type Safety

**Files:**
- Modify: `Zaplr/Core/UIElement.swift`
- Modify: All files using `element.role` comparisons

**Step 1: Create ElementSource enum**

In `Zaplr/Core/UIElement.swift`, add at the top:

```swift
/// Source of UI element data
enum ElementSource {
    case swift(AXUIElement)
    case rust

    var axElement: AXUIElement? {
        switch self {
        case .swift(let element): return element
        case .rust: return nil
        }
    }
}
```

**Step 2: Update UIElement struct**

Replace the existing struct with:

```swift
struct UIElement {
    let title: String
    let role: String  // Keep String for Rust FFI compatibility
    let frame: CGRect
    let source: ElementSource
    let isFromMainContent: Bool

    var axElement: AXUIElement? {
        return source.axElement
    }

    var searchableText: String {
        "\(title) \(role)"
    }

    // MARK: - Type-safe role checking

    /// Check if this element has the specified role
    func hasRole(_ axRole: AXRole) -> Bool {
        return role == axRole.rawValue
    }

    /// Check if this element's role matches any of the specified roles
    func hasAnyRole(_ roles: [AXRole]) -> Bool {
        return roles.contains { role == $0.rawValue }
    }

    /// Initialize from Swift AX extraction
    init(title: String, role: String, frame: CGRect, axElement: AXUIElement, isFromMainContent: Bool) {
        self.title = title
        self.role = role
        self.frame = frame
        self.source = .swift(axElement)
        self.isFromMainContent = isFromMainContent
    }

    /// Initialize from Rust extraction
    init(title: String, role: String, frame: CGRect, isFromMainContent: Bool) {
        self.title = title
        self.role = role
        self.frame = frame
        self.source = .rust
        self.isFromMainContent = isFromMainContent
    }
}
```

**Step 3: Update RustBridge to use new initializer**

In `Zaplr/Rust/RustBridge.swift`, line 156, change:

```swift
// BEFORE
return UIElement(title: title, role: role, frame: frame, axElement: nil, isFromMainContent: false)

// AFTER
return UIElement(title: title, role: role, frame: frame, isFromMainContent: false)
```

**Step 4: Run build and fix compilation errors**

Run: `./build.sh`
Expected: Compilation errors where `axElement` was accessed directly

Fix each error by using `element.axElement` (computed property) instead of direct access.

**Step 5: Commit**

```bash
git add Zaplr/Core/UIElement.swift \
        Zaplr/Rust/RustBridge.swift
git commit -m "refactor: improve UIElement type safety with ElementSource

- Add ElementSource enum to distinguish Swift vs Rust elements
- Replace optional axElement with source-based computed property
- Maintain FFI compatibility with String role
- Improve code clarity and type safety"
```

---

### Task 6: Remove Force Unwraps and Add Error Handling

**Files:**
- Modify: `Zaplr/Core/Extraction/ElementPropertyExtractor.swift`
- Modify: `Zaplr/Core/Extraction/ElementTreeTraversal.swift`

**Step 1: Fix force unwraps in ElementPropertyExtractor**

In `ElementPropertyExtractor.swift`, replace line 648:

```swift
// BEFORE
AXValueGetValue(position as! AXValue, .cgPoint, &point)

// AFTER
guard let positionValue = position as? AXValue,
      AXValueGetValue(positionValue, .cgPoint, &point) else {
    debugLog("⚠️ Failed to get position value")
    return nil
}
```

Repeat for size (line 651):

```swift
// BEFORE
AXValueGetValue(size as! AXValue, .cgSize, &rectSize)

// AFTER
guard let sizeValue = size as? AXValue,
      AXValueGetValue(sizeValue, .cgSize, &rectSize) else {
    debugLog("⚠️ Failed to get size value")
    return nil
}
```

**Step 2: Fix force unwraps in ElementTreeTraversal**

Similar pattern in `ElementTreeTraversal.swift` around lines 943, 1136, 1140.

Replace each occurrence with guard-let pattern.

**Step 3: Run build to verify**

Run: `./build.sh`
Expected: Successful build with no warnings

**Step 4: Commit**

```bash
git add Zaplr/Core/Extraction/ElementPropertyExtractor.swift \
        Zaplr/Core/Extraction/ElementTreeTraversal.swift
git commit -m "refactor: replace force unwraps with safe error handling

- Replace 'as!' with guard-let pattern
- Add logging for failed conversions
- Improve robustness and debugging"
```

---

## Phase 3: Rust Improvements

### Task 7: Extract compute_positions into Smaller Functions

**Files:**
- Modify: `rust-extractor/src/label_placement.rs`

**Step 1: Extract validation function**

Add before `compute_positions`:

```rust
impl LabelPlacer {
    /// Validate and filter invalid labels
    fn validate_labels(&mut self) -> usize {
        let original_count = self.labels.len();

        self.labels.retain(|(label, _)| {
            let mut is_valid = true;

            if label.anchor_x.is_nan() || label.anchor_x.is_infinite() {
                log_to_file(&format!("❌ SKIP: Label '{}' - invalid anchor_x: {}", label.text, label.anchor_x));
                is_valid = false;
            }
            if label.anchor_y.is_nan() || label.anchor_y.is_infinite() {
                log_to_file(&format!("❌ SKIP: Label '{}' - invalid anchor_y: {}", label.text, label.anchor_y));
                is_valid = false;
            }
            if label.label_width.is_nan() || label.label_width.is_infinite() || label.label_width <= 0.0 {
                log_to_file(&format!("❌ SKIP: Label '{}' - invalid label_width: {}", label.text, label.label_width));
                is_valid = false;
            }
            if label.label_height.is_nan() || label.label_height.is_infinite() || label.label_height <= 0.0 {
                log_to_file(&format!("❌ SKIP: Label '{}' - invalid label_height: {}", label.text, label.label_height));
                is_valid = false;
            }

            is_valid
        });

        log_to_file(&format!("✅ Validated: {}/{} labels valid", self.labels.len(), original_count));
        original_count - self.labels.len()
    }
}
```

**Step 2: Extract sort function**

Add:

```rust
impl LabelPlacer {
    /// Sort labels by position (left to right, top to bottom)
    fn sort_labels_by_position(&mut self) {
        log_to_file("🔄 Starting sort...");

        self.labels.sort_by(|a, b| {
            let (label_a, _) = a;
            let (label_b, _) = b;

            // Lexicographic ordering: compare X, then Y
            match label_a.anchor_x.partial_cmp(&label_b.anchor_x) {
                Some(std::cmp::Ordering::Equal) | None => {
                    label_a.anchor_y.partial_cmp(&label_b.anchor_y).unwrap_or(std::cmp::Ordering::Equal)
                }
                Some(ordering) => ordering
            }
        });

        log_to_file(&format!("✅ Sorted {} labels", self.labels.len()));
    }
}
```

**Step 3: Extract position finding logic**

Add:

```rust
impl LabelPlacer {
    /// Find best vertical offset position for a label
    fn find_best_vertical_position(
        &self,
        label: &LabelInput,
        centered_x: f64,
        centered_y: f64,
        label_grid: &SpatialGrid,
        icon_rects: &[Rect],
        icon_index: usize,
        collision_margin: f64,
    ) -> LabelPosition {
        let vertical_step = 5.0;
        let max_offset_close = 35.0;
        let max_offset = 100.0;
        let max_acceptable_distance = 50.0;

        let icon_rect = icon_rects[icon_index];
        let overlaps_other_icon = |test_rect: &Rect| -> bool {
            for (i, other_rect) in icon_rects.iter().enumerate() {
                if i != icon_index && other_rect.intersects(test_rect) {
                    return true;
                }
            }
            false
        };

        let mut found_no_icon: Option<LabelPosition> = None;
        let mut found_with_icon: Option<(LabelPosition, f64)> = None;

        // Phase 1: Search upward (close range)
        for i in 1..=((max_offset_close / vertical_step) as i32) {
            let offset = (i as f64) * vertical_step;
            let test_y = centered_y - offset;

            if test_y >= 0.0 && test_y + label.label_height <= self.screen_height {
                let test_rect = Rect {
                    x: centered_x,
                    y: test_y,
                    width: label.label_width,
                    height: label.label_height,
                };

                if !label_grid.has_collision(test_rect, collision_margin) {
                    let overlaps_icon = overlaps_other_icon(&test_rect);
                    if !overlaps_icon {
                        found_no_icon = Some(LabelPosition { x: centered_x, y: test_y, is_default_position: false });
                        log_to_file(&format!("    ✅ Vertical offset up: -{:.1}px → ({:.1}, {:.1}) [no icon]", offset, centered_x, test_y));
                        break;
                    } else if found_with_icon.is_none() {
                        found_with_icon = Some((LabelPosition { x: centered_x, y: test_y, is_default_position: false }, offset));
                    }
                }
            }
        }

        // Phase 2: Search upward (extended range)
        if found_no_icon.is_none() {
            for i in ((max_offset_close / vertical_step) as i32 + 1)..=((max_offset / vertical_step) as i32) {
                let offset = (i as f64) * vertical_step;
                let test_y = centered_y - offset;

                if test_y >= 0.0 && test_y + label.label_height <= self.screen_height {
                    let test_rect = Rect {
                        x: centered_x,
                        y: test_y,
                        width: label.label_width,
                        height: label.label_height,
                    };

                    if !label_grid.has_collision(test_rect, collision_margin) && !overlaps_other_icon(&test_rect) {
                        found_no_icon = Some(LabelPosition { x: centered_x, y: test_y, is_default_position: false });
                        break;
                    }
                }
            }
        }

        // Phase 3: Search downward if needed
        let has_good_close_position = match &found_no_icon {
            Some(pos) => (pos.y - centered_y).abs() <= max_offset_close,
            None => false
        };

        if !has_good_close_position {
            for i in 1..=((max_offset / vertical_step) as i32) {
                let offset = (i as f64) * vertical_step;
                let test_y = centered_y + offset;

                if test_y >= 0.0 && test_y + label.label_height <= self.screen_height {
                    let test_rect = Rect {
                        x: centered_x,
                        y: test_y,
                        width: label.label_width,
                        height: label.label_height,
                    };

                    if !label_grid.has_collision(test_rect, collision_margin) {
                        let overlaps_icon = overlaps_other_icon(&test_rect);
                        if !overlaps_icon {
                            let current_best_dist = match &found_no_icon {
                                Some(pos) => (pos.y - centered_y).abs(),
                                None => f64::MAX
                            };

                            if offset < current_best_dist {
                                found_no_icon = Some(LabelPosition { x: centered_x, y: test_y, is_default_position: false });
                                break;
                            }
                        } else if found_with_icon.is_none() {
                            found_with_icon = Some((LabelPosition { x: centered_x, y: test_y, is_default_position: false }, offset));
                        }
                    }
                }
            }
        }

        // Choose best position
        match (found_no_icon, found_with_icon) {
            (Some(pos_no_icon), Some((pos_with_icon, offset_with_icon))) => {
                let dist_no_icon = (pos_no_icon.y - centered_y).abs();

                if dist_no_icon <= max_acceptable_distance {
                    pos_no_icon
                } else if offset_with_icon <= max_offset_close {
                    pos_with_icon
                } else if offset_with_icon < dist_no_icon {
                    pos_with_icon
                } else {
                    pos_no_icon
                }
            }
            (Some(pos), None) => pos,
            (None, Some((pos, _))) => pos,
            (None, None) => {
                log_to_file("    ⚠️  FALLBACK: using centered position despite collision");
                LabelPosition { x: centered_x, y: centered_y, is_default_position: true }
            }
        }
    }
}
```

**Step 4: Refactor compute_positions to use extracted functions**

Replace the body of `compute_positions` with:

```rust
pub fn compute_positions(&mut self) -> Vec<LabelPosition> {
    let _ = std::fs::write("/tmp/zaplr-label-placement.log", "");

    log_to_file(&format!("🦀 [Rust LabelPlacer] Starting optimized algorithm for {} labels", self.labels.len()));

    // Step 1: Validate
    self.validate_labels();

    // Step 2: Sort
    self.sort_labels_by_position();

    // Step 3: Initialize spatial grids
    log_to_file("🔄 Creating spatial grids...");
    let mut label_grid = SpatialGrid::new(100.0);
    let mut icon_grid = SpatialGrid::new(100.0);

    let icon_rects: Vec<Rect> = self.labels.iter().map(|(label, _)| {
        let icon_rect = Rect {
            x: label.anchor_x - label.icon_width / 2.0,
            y: label.anchor_y - label.icon_height / 2.0,
            width: label.icon_width,
            height: label.icon_height,
        };
        icon_grid.add(icon_rect);
        icon_rect
    }).collect();

    log_to_file(&format!("✅ Created {} icon_rects", icon_rects.len()));

    // Step 4: Greedy placement
    let mut positions = vec![LabelPosition { x: 0.0, y: 0.0, is_default_position: false }; self.labels.len()];
    let collision_margin = 2.0;

    for (icon_index, (label, original_index)) in self.labels.iter().enumerate() {
        let centered_x = label.anchor_x - label.label_width / 2.0;
        let centered_y = label.anchor_y - label.label_height / 2.0;

        let test_rect = Rect {
            x: centered_x,
            y: centered_y,
            width: label.label_width,
            height: label.label_height,
        };

        let has_collision = label_grid.has_collision(test_rect, collision_margin);
        let in_bounds = centered_x >= 0.0 && centered_x + label.label_width <= self.screen_width &&
                       centered_y >= 0.0 && centered_y + label.label_height <= self.screen_height;

        let final_position = if !has_collision && in_bounds {
            log_to_file(&format!("    ✅ Centered on icon: no collision at ({:.1}, {:.1})", centered_x, centered_y));
            LabelPosition { x: centered_x, y: centered_y, is_default_position: true }
        } else {
            self.find_best_vertical_position(label, centered_x, centered_y, &label_grid, &icon_rects, icon_index, collision_margin)
        };

        // Clamp to screen bounds
        let mut clamped_position = final_position;
        clamped_position.x = clamped_position.x.max(0.0).min(self.screen_width - label.label_width);
        clamped_position.y = clamped_position.y.max(0.0).min(self.screen_height - label.label_height);

        positions[*original_index] = clamped_position;

        let label_rect = Rect {
            x: clamped_position.x,
            y: clamped_position.y,
            width: label.label_width,
            height: label.label_height,
        };
        label_grid.add(label_rect);
    }

    log_to_file(&format!("🦀 [Summary] Placed {} labels", self.labels.len()));

    positions
}
```

**Step 5: Run Rust tests**

Run: `cd rust-extractor && cargo test`
Expected: All tests pass

**Step 6: Commit**

```bash
git add rust-extractor/src/label_placement.rs
git commit -m "refactor(rust): extract compute_positions into focused functions

- Extract validate_labels() for validation logic
- Extract sort_labels_by_position() for sorting
- Extract find_best_vertical_position() for position finding
- Reduce compute_positions from 306 to ~80 lines
- Improve readability and maintainability"
```

---

### Task 8: Add Debug Logging Feature Flag

**Files:**
- Modify: `rust-extractor/Cargo.toml`
- Modify: `rust-extractor/src/extractor.rs`
- Modify: `rust-extractor/src/label_placement.rs`

**Step 1: Add feature flag to Cargo.toml**

In `rust-extractor/Cargo.toml`, add:

```toml
[features]
default = []
debug-logging = []
```

**Step 2: Create debug_log macro in extractor.rs**

At the top of `rust-extractor/src/extractor.rs`:

```rust
/// Debug logging macro - only logs if debug-logging feature is enabled
macro_rules! debug_log {
    ($($arg:tt)*) => {
        #[cfg(feature = "debug-logging")]
        println!($($arg)*);
    };
}
```

**Step 3: Replace all println! with debug_log!**

In `extractor.rs`, replace:

```rust
// BEFORE
println!("🦀 extract_elements: Starting extraction for PID {}", pid);

// AFTER
debug_log!("🦀 extract_elements: Starting extraction for PID {}", pid);
```

Repeat for all 15+ println! statements in the file.

**Step 4: Do same for label_placement.rs**

Add macro at top, replace all `log_to_file` calls with conditional compilation:

```rust
macro_rules! debug_log_file {
    ($($arg:tt)*) => {
        #[cfg(feature = "debug-logging")]
        log_to_file(&format!($($arg)*));
    };
}
```

Replace all `log_to_file(...)` with `debug_log_file!(...)`.

**Step 5: Test with and without feature**

Run without feature:
```bash
cd rust-extractor && cargo build --release
```
Expected: No logging output

Run with feature:
```bash
cd rust-extractor && cargo build --release --features debug-logging
```
Expected: Logging output visible

**Step 6: Commit**

```bash
git add rust-extractor/Cargo.toml \
        rust-extractor/src/extractor.rs \
        rust-extractor/src/label_placement.rs
git commit -m "feat(rust): add debug-logging feature flag

- Add debug_log! macro for conditional logging
- Replace println! with feature-gated logging
- Reduce production binary size and overhead
- Enable with --features debug-logging"
```

---

## Phase 4: Documentation & Cleanup

### Task 9: Remove Commented Code and Dead Code

**Files:**
- Modify: `Zaplr/Core/ElementFilter.swift`
- Modify: `Zaplr/UI/OverlayWindow.swift`

**Step 1: Remove commented example in ElementFilter.swift**

In `ElementFilter.swift`, delete lines 277-314 (the large commented example block).

**Step 2: Remove unused hasVisibleTextChild caching**

In `OverlayWindow.swift`, the `hasVisibleTextChild` method (lines 863-922) and its caching (lines 816-830) are no longer used. Comment says it was for icon detection, but that code path is commented out.

Search for usages:
```bash
grep -r "hasVisibleTextChild" Zaplr/
```

If only definition found, remove the entire method and its cache helpers.

**Step 3: Remove unused isIconElement**

In `OverlayWindow.swift`, search for `isIconElement` usages:

```bash
grep -r "isIconElement" Zaplr/
```

If only definition found (not called), remove the method.

**Step 4: Run build to verify**

Run: `./build.sh`
Expected: Successful build

**Step 5: Commit**

```bash
git add Zaplr/Core/ElementFilter.swift \
        Zaplr/UI/OverlayWindow.swift
git commit -m "refactor: remove commented code and unused methods

- Remove 75-line commented example from ElementFilter
- Remove unused hasVisibleTextChild method and cache
- Remove unused isIconElement method
- Clean up codebase"
```

---

### Task 10: Create Architecture Documentation

**Files:**
- Create: `docs/architecture/swift-structure.md`
- Create: `docs/architecture/rust-structure.md`
- Create: `docs/architecture/refactoring-summary.md`

**Step 1: Document Swift structure**

Create `docs/architecture/swift-structure.md`:

```markdown
# Swift Architecture

## Core Modules

### Extraction Pipeline
- **ExtractionCoordinator** - Orchestrates extraction and filtering
- **AccessibilityExtractor** - Main extraction class
- **ElementPropertyExtractor** - AX attribute access
- **SpecialCaseHandlers** - App-specific logic (browsers, Finder)
- **AccessibilityCache** - Caching for performance
- **ElementDeduplicator** - Duplicate removal
- **ElementTreeTraversal** - Tree traversal and filtering

### Filtering
- **ElementFilterEngine** - Strategy pattern for filtering
- **ElementFilterStrategy** - Protocol for filter strategies
- **FinderFilterStrategy** - Finder-specific filtering
- **BrowserContentStrategy** - Browser content detection
- **GoogleSearchStrategy** - Google search results

### Services
- **ElementSearchService** - Extraction + fuzzy matching
- **HighlightCoordinator** - Highlight rendering coordination
- **ClickHandler** - Element clicking logic
- **KeyboardEventRouter** - Keyboard event routing

### UI
- **OverlayWindow** - Main overlay window
- **OverlayWindowController** - Overlay logic
- **SearchView** - Search input UI
- **HighlightRenderer** - Highlight rendering

## Data Flow

1. Hotkey pressed → HotkeyManager
2. AppDelegate.showOverlay() → OverlayWindowController.show()
3. ElementSearchService.extractAndFilter() → ExtractionCoordinator
4. AccessibilityExtractor → ElementTreeTraversal → UIElements
5. ElementFilterEngine.filter() → Filtered elements
6. FuzzyMatcher.match() → Search results
7. HighlightCoordinator.updateHighlights() → Rendered highlights

## Dependencies

```
ZaplrApp (AppDelegate)
  ├── HotkeyManager
  ├── MenuBarManager
  ├── LicenseManager
  ├── OverlayWindowController
  │   ├── ElementSearchService
  │   │   ├── ExtractionCoordinator
  │   │   │   ├── AccessibilityExtractor
  │   │   │   └── ElementFilterEngine
  │   │   └── FuzzyMatcher
  │   └── HighlightCoordinator
  ├── ClickHandler
  └── KeyboardEventRouter
```
```

**Step 2: Document Rust structure**

Create `docs/architecture/rust-structure.md`:

```markdown
# Rust Architecture

## Modules

### Extraction
- **extractor** - Main extraction logic
- **ax_bindings** - AX API C bindings
- **ax_objc** - Objective-C bridge via core-foundation
- **errors** - Structured error types

### Label Placement
- **label_placement** - Greedy label placement algorithm
  - `SpatialGrid` - O(1) collision detection
  - `LabelPlacer` - Main placement coordinator
  - `Direction` - Label position preferences

### Utilities
- **fuzzy_matcher** - Hybrid fuzzy matching (skim + levenshtein)
- **ffi_safety** - Safe FFI helpers

## FFI Interface

### Element Extraction
```c
ExtractionResult* zaplr_extract_elements(int32_t pid, int32_t window_id);
void zaplr_free_result(ExtractionResult* result);
```

### Label Placement
```c
LabelPlacerOpaque* zaplr_label_placer_create(double width, double height);
void zaplr_label_placer_add(LabelPlacerOpaque*, LabelInputC);
LabelPositionC* zaplr_label_placer_compute(LabelPlacerOpaque*, size_t*);
void zaplr_label_placer_free(LabelPlacerOpaque*);
```

### Fuzzy Matching
```c
int32_t fuzzy_match_hybrid(const char* pattern, const char* text);
```

## Performance

- Element extraction: 20-500ms (app-dependent)
- Label placement: <1ms for 100 labels
- Fuzzy matching: <0.1ms per match
- Memory: Auto-managed via FFI free functions
```

**Step 3: Document refactoring summary**

Create `docs/architecture/refactoring-summary.md`:

```markdown
# Refactoring Summary

## Goals Achieved

1. ✅ Split monolithic files into focused modules
2. ✅ Replaced manual logging with Logger.shared
3. ✅ Extracted services from controllers
4. ✅ Improved type safety (ElementSource)
5. ✅ Removed force unwraps
6. ✅ Split Rust functions into smaller units
7. ✅ Added debug logging feature flag
8. ✅ Removed dead code and comments

## Metrics

### Lines of Code Reduction

| File | Before | After | Reduction |
|------|--------|-------|-----------|
| AccessibilityExtractor.swift | 1319 | ~250 | -81% |
| OverlayWindow.swift | 1111 | ~700 | -37% |
| ZaplrApp.swift (AppDelegate) | 770 | ~500 | -35% |
| label_placement.rs (compute_positions) | 306 | ~80 | -74% |

### New Files Created

**Swift:**
- Zaplr/Core/Extraction/ElementPropertyExtractor.swift
- Zaplr/Core/Extraction/SpecialCaseHandlers.swift
- Zaplr/Core/Extraction/AccessibilityCache.swift
- Zaplr/Core/Extraction/ElementDeduplicator.swift
- Zaplr/Core/Extraction/ElementTreeTraversal.swift
- Zaplr/Services/ElementSearchService.swift
- Zaplr/Services/HighlightCoordinator.swift
- Zaplr/Services/ClickHandler.swift
- Zaplr/Services/KeyboardEventRouter.swift

**Total:** 9 new focused files

## Benefits

### Maintainability
- Smaller files easier to understand
- Clear separation of concerns
- Focused responsibilities

### Testability
- Services can be tested in isolation
- Dependency injection enabled
- Mock-friendly interfaces

### Performance
- No performance regression
- Debug logging optional (Rust feature flag)
- Same caching strategy maintained

## Future Improvements

1. Add unit tests for extracted services
2. Consider R-tree for spatial navigation
3. Smart cache invalidation (event-based)
4. Add property-based tests for Rust
```

**Step 4: Commit**

```bash
git add docs/architecture/
git commit -m "docs: add architecture documentation

- Document Swift module structure
- Document Rust module structure
- Summarize refactoring changes and metrics
- Provide future improvement roadmap"
```

---

## Summary

This refactoring plan addresses all identified code quality issues:

**Phase 1** - Split monolithic files and extract services (Tasks 1-4)
**Phase 2** - Improve type safety and error handling (Tasks 5-6)
**Phase 3** - Rust code improvements (Tasks 7-8)
**Phase 4** - Clean up and document (Tasks 9-10)

**Total estimated time:** 4-6 hours for full implementation

**Risk assessment:** Low - all changes maintain existing behavior, focus on structure not logic.

**Testing strategy:** Build after each task, run existing tests, manual verification of overlay functionality.
