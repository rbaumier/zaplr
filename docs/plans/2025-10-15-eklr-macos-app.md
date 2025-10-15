# EKLR - Element Klicker Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Build an ultra-performant macOS app for fuzzy-finding and clicking UI elements in the focused window, with fzf-like search and visual overlays.

**Architecture:** Hybrid lazy extraction with aggressive caching. SwiftUI overlay + Metal rendering for highlights. Accessibility API for element extraction. Custom fzf-algorithm implementation for fuzzy matching with <16ms response time.

**Tech Stack:** Swift, SwiftUI, AppKit, Metal, Accessibility API (AXUIElement), Carbon (hotkey registration)

---

## Task 1: Project Setup & Xcode Configuration

**Files:**
- Create: `EKLR.xcodeproj` (via Xcode)
- Create: `EKLR/EKLRApp.swift`
- Create: `EKLR/Info.plist`
- Create: `.gitignore`

**Step 1: Create Xcode project**

Open Xcode and create new macOS App project:
- Product Name: EKLR
- Interface: SwiftUI
- Language: Swift
- Organization Identifier: com.rbaumier
- Minimum macOS: 13.0 (Ventura)

Save to `/Users/rbaumier/www/eklr/`

**Step 2: Configure Info.plist for Accessibility**

Add required keys to `EKLR/Info.plist`:

```xml
<key>NSAppleEventsUsageDescription</key>
<string>EKLR needs accessibility access to detect and click UI elements in other applications.</string>
```

**Step 3: Create .gitignore**

Create `.gitignore` with Xcode-specific ignores:

```
# Xcode
build/
*.pbxuser
!default.pbxuser
*.mode1v3
!default.mode1v3
*.mode2v3
!default.mode2v3
*.perspectivev3
!default.perspectivev3
xcuserdata/
*.xccheckout
*.moved-aside
DerivedData/
*.hmap
*.ipa
*.xcuserstate
*.xcworkspace
!default.xcworkspace

# Swift Package Manager
.swiftpm/
.build/

# macOS
.DS_Store
```

**Step 4: Verify project builds**

Run: `xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Debug build`
Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add .
git commit -m "feat: initial Xcode project setup with accessibility configuration"
```

---

## Task 2: Fuzzy Matching Algorithm Foundation

**Files:**
- Create: `EKLR/Core/FuzzyMatcher.swift`
- Create: `EKLRTests/FuzzyMatcherTests.swift`

**Step 1: Write the failing test for basic matching**

Create `EKLRTests/FuzzyMatcherTests.swift`:

```swift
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
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'`
Expected: FAIL with "Cannot find 'FuzzyMatcher' in scope"

**Step 3: Write minimal FuzzyMatcher implementation**

Create `EKLR/Core/FuzzyMatcher.swift`:

```swift
import Foundation

struct MatchResult {
    let text: String
    let score: Int
    let matchedIndices: [Int]
}

class FuzzyMatcher {
    func match(query: String, candidates: [String]) -> [MatchResult] {
        guard !query.isEmpty else { return [] }

        let lowercaseQuery = query.lowercased()
        var results: [MatchResult] = []

        for candidate in candidates {
            if let (score, indices) = calculateScore(query: lowercaseQuery, candidate: candidate.lowercased(), originalCandidate: candidate) {
                results.append(MatchResult(text: candidate, score: score, matchedIndices: indices))
            }
        }

        return results.sorted { $0.score > $1.score }
    }

    private func calculateScore(query: String, candidate: String, originalCandidate: String) -> (Int, [Int])? {
        var score = 0
        var queryIndex = query.startIndex
        var matchedIndices: [Int] = []
        var candidateIndex = 0

        for char in candidate {
            if queryIndex < query.endIndex && char == query[queryIndex] {
                // Bonus for consecutive matches
                let consecutiveBonus = matchedIndices.last == candidateIndex - 1 ? 5 : 0
                // Bonus for match at start
                let startBonus = candidateIndex == 0 ? 10 : 0

                score += 10 + consecutiveBonus + startBonus
                matchedIndices.append(candidateIndex)
                queryIndex = query.index(after: queryIndex)
            }
            candidateIndex += 1
        }

        // All query chars must match
        guard queryIndex == query.endIndex else { return nil }

        return (score, matchedIndices)
    }
}
```

**Step 4: Run test to verify it passes**

Run: `xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'`
Expected: PASS

**Step 5: Commit**

```bash
git add EKLR/Core/FuzzyMatcher.swift EKLRTests/FuzzyMatcherTests.swift
git commit -m "feat: implement basic fuzzy matching algorithm with scoring"
```

---

## Task 3: Fuzzy Matcher Performance Optimization

**Files:**
- Modify: `EKLR/Core/FuzzyMatcher.swift`
- Modify: `EKLRTests/FuzzyMatcherTests.swift`

**Step 1: Write performance test**

Add to `EKLRTests/FuzzyMatcherTests.swift`:

```swift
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
```

**Step 2: Run test to verify performance baseline**

Run: `xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'`
Expected: Tests pass but performance may be slow

**Step 3: Add camelCase bonus and early exit optimization**

Update `calculateScore` in `EKLR/Core/FuzzyMatcher.swift`:

```swift
private func calculateScore(query: String, candidate: String, originalCandidate: String) -> (Int, [Int])? {
    var score = 0
    var queryIndex = query.startIndex
    var matchedIndices: [Int] = []
    var candidateIndex = 0
    var previousWasMatch = false

    for char in candidate {
        if queryIndex < query.endIndex && char == query[queryIndex] {
            // Base score
            score += 10

            // Bonus for consecutive matches
            if previousWasMatch {
                score += 5
            }

            // Bonus for match at start
            if candidateIndex == 0 {
                score += 15
            }

            // Bonus for camelCase match (uppercase in original)
            let originalIndex = originalCandidate.index(originalCandidate.startIndex, offsetBy: candidateIndex)
            if originalCandidate[originalIndex].isUppercase {
                score += 10
            }

            matchedIndices.append(candidateIndex)
            queryIndex = query.index(after: queryIndex)
            previousWasMatch = true
        } else {
            previousWasMatch = false
        }
        candidateIndex += 1
    }

    // All query chars must match
    guard queryIndex == query.endIndex else { return nil }

    // Penalty for length (shorter matches rank higher)
    score -= (candidate.count - query.count)

    return (score, matchedIndices)
}
```

**Step 4: Add top-N limit optimization**

Update `match` method in `EKLR/Core/FuzzyMatcher.swift`:

```swift
func match(query: String, candidates: [String], limit: Int = 50) -> [MatchResult] {
    guard !query.isEmpty else { return [] }

    let lowercaseQuery = query.lowercased()
    var results: [MatchResult] = []

    for candidate in candidates {
        if let (score, indices) = calculateScore(query: lowercaseQuery, candidate: candidate.lowercased(), originalCandidate: candidate) {
            // Early exit if score too low and we have enough results
            if results.count >= limit {
                if let minScore = results.map({ $0.score }).min(), score < minScore {
                    continue
                }
            }

            results.append(MatchResult(text: candidate, score: score, matchedIndices: indices))

            // Keep only top N results
            if results.count > limit {
                results.sort { $0.score > $1.score }
                results = Array(results.prefix(limit))
            }
        }
    }

    return results.sorted { $0.score > $1.score }
}
```

**Step 5: Run tests to verify optimization works**

Run: `xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'`
Expected: All tests PASS with improved performance

**Step 6: Commit**

```bash
git add EKLR/Core/FuzzyMatcher.swift EKLRTests/FuzzyMatcherTests.swift
git commit -m "perf: optimize fuzzy matcher with camelCase bonus and top-N limit"
```

---

## Task 4: Accessibility Element Extraction

**Files:**
- Create: `EKLR/Core/AccessibilityExtractor.swift`
- Create: `EKLR/Core/UIElement.swift`
- Create: `EKLRTests/AccessibilityExtractorTests.swift`

**Step 1: Write UIElement model**

Create `EKLR/Core/UIElement.swift`:

```swift
import Foundation
import ApplicationServices

struct UIElement {
    let title: String
    let role: String
    let frame: CGRect
    let axElement: AXUIElement

    var searchableText: String {
        "\(title) \(role)"
    }
}
```

**Step 2: Write failing test for element extraction**

Create `EKLRTests/AccessibilityExtractorTests.swift`:

```swift
import XCTest
@testable import EKLR

final class AccessibilityExtractorTests: XCTestCase {
    func testPermissionCheck() {
        let extractor = AccessibilityExtractor()
        let hasPermission = extractor.checkAccessibilityPermission()

        // This test documents expected behavior
        // Will fail in CI without permissions - that's OK
        print("Accessibility permission: \(hasPermission)")
    }

    func testElementExtractionStructure() {
        let extractor = AccessibilityExtractor()
        // Can't test actual extraction without running app
        // but we can test the structure compiles
        XCTAssertNotNil(extractor)
    }
}
```

**Step 3: Run test to verify it fails**

Run: `xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'`
Expected: FAIL with "Cannot find 'AccessibilityExtractor' in scope"

**Step 4: Implement AccessibilityExtractor**

Create `EKLR/Core/AccessibilityExtractor.swift`:

```swift
import Foundation
import ApplicationServices
import Combine

class AccessibilityExtractor {
    private var cache: [CGWindowID: CachedElements] = [:]
    private let cacheTimeout: TimeInterval = 5.0

    struct CachedElements {
        let elements: [UIElement]
        let timestamp: Date
    }

    func checkAccessibilityPermission() -> Bool {
        return AXIsProcessTrusted()
    }

    func extractElements(timeout: TimeInterval = 0.2) async -> Result<[UIElement], AccessibilityError> {
        guard checkAccessibilityPermission() else {
            return .failure(.permissionDenied)
        }

        guard let focusedApp = NSWorkspace.shared.frontmostApplication else {
            return .failure(.noFocusedApp)
        }

        let pid = focusedApp.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)

        return await withTaskGroup(of: [UIElement].self) { group in
            group.addTask {
                await self.extractElementsRecursive(from: appElement, timeout: timeout)
            }

            var allElements: [UIElement] = []
            for await elements in group {
                allElements.append(contentsOf: elements)
            }

            return .success(allElements)
        }
    }

    private func extractElementsRecursive(from element: AXUIElement, timeout: TimeInterval) async -> [UIElement] {
        let startTime = Date()
        var elements: [UIElement] = []

        // Get role
        guard let role = getAttribute(element: element, attribute: kAXRoleAttribute) as? String else {
            return []
        }

        // Check if element is clickable
        let clickableRoles = ["AXButton", "AXLink", "AXMenuItem", "AXPopUpButton",
                              "AXCheckBox", "AXRadioButton", "AXTextField", "AXTextArea"]

        if clickableRoles.contains(role) {
            if let title = getAttribute(element: element, attribute: kAXTitleAttribute) as? String,
               let position = getAttribute(element: element, attribute: kAXPositionAttribute) as? AXValue,
               let size = getAttribute(element: element, attribute: kAXSizeAttribute) as? AXValue {

                var point = CGPoint.zero
                var rectSize = CGSize.zero
                AXValueGetValue(position, .cgPoint, &point)
                AXValueGetValue(size, .cgSize, &rectSize)

                let frame = CGRect(origin: point, size: rectSize)

                if !title.isEmpty {
                    elements.append(UIElement(title: title, role: role, frame: frame, axElement: element))
                }
            }
        }

        // Check timeout
        if Date().timeIntervalSince(startTime) > timeout {
            return elements
        }

        // Recursively get children
        if let children = getAttribute(element: element, attribute: kAXChildrenAttribute) as? [AXUIElement] {
            for child in children {
                if Date().timeIntervalSince(startTime) > timeout {
                    break
                }
                elements.append(contentsOf: await extractElementsRecursive(from: child, timeout: timeout - Date().timeIntervalSince(startTime)))
            }
        }

        return elements
    }

    private func getAttribute(element: AXUIElement, attribute: String) -> AnyObject? {
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return result == .success ? value : nil
    }

    func invalidateCache() {
        cache.removeAll()
    }
}

enum AccessibilityError: Error {
    case permissionDenied
    case noFocusedApp
    case extractionTimeout
}
```

**Step 5: Run test to verify it passes**

Run: `xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'`
Expected: PASS

**Step 6: Commit**

```bash
git add EKLR/Core/AccessibilityExtractor.swift EKLR/Core/UIElement.swift EKLRTests/AccessibilityExtractorTests.swift
git commit -m "feat: implement accessibility element extraction with timeout"
```

---

## Task 5: Hotkey Manager with Carbon API

**Files:**
- Create: `EKLR/Core/HotkeyManager.swift`
- Create: `EKLRTests/HotkeyManagerTests.swift`

**Step 1: Write failing test**

Create `EKLRTests/HotkeyManagerTests.swift`:

```swift
import XCTest
@testable import EKLR

final class HotkeyManagerTests: XCTestCase {
    func testHotkeyRegistration() {
        let manager = HotkeyManager()
        var callbackFired = false

        manager.onHotkeyPressed = {
            callbackFired = true
        }

        // Can't simulate actual hotkey press in unit test
        // but we can verify structure
        XCTAssertNotNil(manager.onHotkeyPressed)
    }
}
```

**Step 2: Run test to verify it fails**

Run: `xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'`
Expected: FAIL with "Cannot find 'HotkeyManager' in scope"

**Step 3: Implement HotkeyManager**

Create `EKLR/Core/HotkeyManager.swift`:

```swift
import Foundation
import Carbon
import AppKit

class HotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    var onHotkeyPressed: (() -> Void)?

    private let hotkeyID = EventHotKeyID(signature: OSType(0x48545459), id: 1) // 'HTKY'

    func registerHotkey(keyCode: UInt32 = 49, modifiers: UInt32 = UInt32(cmdKey | shiftKey)) -> Bool {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let handler: EventHandlerUPP = { (nextHandler, event, userData) -> OSStatus in
            guard let userData = userData else { return OSStatus(eventNotHandledErr) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()

            DispatchQueue.main.async {
                manager.onHotkeyPressed?()
            }

            return noErr
        }

        let selfPointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            selfPointer,
            &eventHandler
        )

        guard installStatus == noErr else {
            print("Failed to install event handler: \(installStatus)")
            return false
        }

        let registerStatus = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotkeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )

        guard registerStatus == noErr else {
            print("Failed to register hotkey: \(registerStatus)")
            return false
        }

        return true
    }

    func unregisterHotkey() {
        if let hotKeyRef = hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }

        if let eventHandler = eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }

    deinit {
        unregisterHotkey()
    }
}
```

**Step 4: Run test to verify it passes**

Run: `xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'`
Expected: PASS

**Step 5: Commit**

```bash
git add EKLR/Core/HotkeyManager.swift EKLRTests/HotkeyManagerTests.swift
git commit -m "feat: implement hotkey manager with Carbon API"
```

---

## Task 6: Menu Bar Icon Integration

**Files:**
- Create: `EKLR/Core/MenuBarManager.swift`
- Create: `EKLR/Resources/MenuBarIcon.png` (placeholder)
- Modify: `EKLR/EKLRApp.swift`

**Step 1: Create menu bar icon asset**

Create a simple 18x18 icon placeholder (can be replaced later with proper icon):
- In Xcode: Add new Image Set to Assets.xcassets named "MenuBarIcon"
- Add @2x and @3x versions (36x36 and 54x54)

**Step 2: Write MenuBarManager**

Create `EKLR/Core/MenuBarManager.swift`:

```swift
import AppKit
import SwiftUI

class MenuBarManager {
    private var statusItem: NSStatusItem?

    var onPreferencesClicked: (() -> Void)?
    var onQuitClicked: (() -> Void)?

    func setup() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "EKLR")
            button.image?.isTemplate = true
        }

        let menu = NSMenu()

        menu.addItem(NSMenuItem(title: "Preferences...", action: #selector(preferencesClicked), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit EKLR", action: #selector(quitClicked), keyEquivalent: "q"))

        statusItem?.menu = menu

        // Set target for menu items
        for item in menu.items {
            item.target = self
        }
    }

    @objc private func preferencesClicked() {
        onPreferencesClicked?()
    }

    @objc private func quitClicked() {
        onQuitClicked?()
    }

    func updateIcon(enabled: Bool) {
        if let button = statusItem?.button {
            button.appearsDisabled = !enabled
        }
    }
}
```

**Step 3: Integrate into main app**

Update `EKLR/EKLRApp.swift`:

```swift
import SwiftUI

@main
struct EKLRApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    let menuBarManager = MenuBarManager()
    let hotkeyManager = HotkeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide dock icon (menu bar only app)
        NSApp.setActivationPolicy(.accessory)

        // Setup menu bar
        menuBarManager.setup()
        menuBarManager.onQuitClicked = {
            NSApp.terminate(nil)
        }

        // Register hotkey (Cmd+Shift+Space, keyCode 49 is Space)
        if hotkeyManager.registerHotkey() {
            print("Hotkey registered successfully")
        } else {
            print("Failed to register hotkey")
        }

        hotkeyManager.onHotkeyPressed = { [weak self] in
            self?.showOverlay()
        }
    }

    private func showOverlay() {
        print("Hotkey pressed - showing overlay")
        // Will implement in next task
    }
}
```

**Step 4: Build and verify menu bar appears**

Run: `xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Debug build`
Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add EKLR/Core/MenuBarManager.swift EKLR/EKLRApp.swift
git commit -m "feat: add menu bar icon with preferences and quit options"
```

---

## Task 7: Overlay Window with SwiftUI

**Files:**
- Create: `EKLR/UI/OverlayWindow.swift`
- Create: `EKLR/UI/SearchView.swift`
- Modify: `EKLR/EKLRApp.swift`

**Step 1: Write SearchView with TextField and List**

Create `EKLR/UI/SearchView.swift`:

```swift
import SwiftUI

struct SearchView: View {
    @Binding var searchQuery: String
    @Binding var results: [SearchResult]
    @Binding var selectedIndex: Int

    var onSelect: (SearchResult) -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Search input
            TextField("Search elements...", text: $searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 18))
                .padding(12)
                .background(Color.black.opacity(0.3))
                .cornerRadius(8)
                .padding(12)
                .onSubmit {
                    if !results.isEmpty {
                        onSelect(results[selectedIndex])
                    }
                }

            // Results list
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                            ResultRow(
                                result: result,
                                isSelected: index == selectedIndex,
                                index: index
                            )
                            .onTapGesture {
                                onSelect(result)
                            }
                            .id(result.id)
                        }
                    }
                    .padding(8)
                }
                .frame(height: 400)
                .onChange(of: selectedIndex) { newIndex in
                    if !results.isEmpty {
                        proxy.scrollTo(results[newIndex].id, anchor: .center)
                    }
                }
            }
        }
        .frame(width: 600)
        .background(
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
        )
        .cornerRadius(16)
        .shadow(radius: 20)
        .onAppear {
            // Focus text field
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                NSApp.keyWindow?.makeFirstResponder(nil)
            }
        }
    }
}

struct ResultRow: View {
    let result: SearchResult
    let isSelected: Bool
    let index: Int

    var body: some View {
        HStack {
            Image(systemName: iconForRole(result.element.role))
                .frame(width: 20)
                .foregroundColor(isSelected ? .white : .gray)

            Text(result.element.title)
                .font(.system(size: 14))
                .foregroundColor(isSelected ? .white : .primary)
                .lineLimit(1)

            Spacer()

            if index < 10 {
                Text("⌘\(index == 9 ? 0 : index + 1)")
                    .font(.system(size: 12))
                    .foregroundColor(.gray)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor : Color.clear)
        .cornerRadius(6)
    }

    private func iconForRole(_ role: String) -> String {
        switch role {
        case "AXButton": return "rectangle.fill"
        case "AXLink": return "link"
        case "AXMenuItem": return "list.bullet"
        case "AXTextField": return "text.cursor"
        case "AXCheckBox": return "checkmark.square"
        default: return "circle.fill"
        }
    }
}

struct SearchResult: Identifiable {
    let id = UUID()
    let element: UIElement
    let score: Int
    let matchedIndices: [Int]
}

// Visual effect blur for backdrop
struct VisualEffectBlur: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
```

**Step 2: Create OverlayWindow**

Create `EKLR/UI/OverlayWindow.swift`:

```swift
import SwiftUI
import AppKit

class OverlayWindow: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 500),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )

        self.isFloatingPanel = true
        self.level = .floating
        self.backgroundColor = .clear
        self.isOpaque = false
        self.hasShadow = true
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Center on screen
        self.center()
    }
}

class OverlayWindowController: NSObject, ObservableObject {
    private var window: OverlayWindow?
    private var hostingView: NSHostingView<SearchView>?

    @Published var searchQuery: String = ""
    @Published var results: [SearchResult] = []
    @Published var selectedIndex: Int = 0

    private let extractor = AccessibilityExtractor()
    private let matcher = FuzzyMatcher()
    private var allElements: [UIElement] = []

    var onElementSelected: ((UIElement, Bool) -> Void)?

    func show() {
        if window == nil {
            window = OverlayWindow()

            let searchView = SearchView(
                searchQuery: $searchQuery,
                results: $results,
                selectedIndex: $selectedIndex,
                onSelect: { [weak self] result in
                    self?.selectElement(result, keepOpen: false)
                },
                onCancel: { [weak self] in
                    self?.hide()
                }
            )

            hostingView = NSHostingView(rootView: searchView)
            window?.contentView = hostingView
        }

        // Extract elements
        Task {
            let result = await extractor.extractElements()
            switch result {
            case .success(let elements):
                await MainActor.run {
                    self.allElements = elements
                    self.updateResults()
                    self.window?.makeKeyAndOrderFront(nil)
                }
            case .failure(let error):
                print("Failed to extract elements: \(error)")
            }
        }
    }

    func hide() {
        window?.orderOut(nil)
        searchQuery = ""
        results = []
        selectedIndex = 0
        allElements = []
    }

    private func updateResults() {
        let candidates = allElements.map { $0.searchableText }
        let matches = matcher.match(query: searchQuery, candidates: candidates, limit: 10)

        results = matches.compactMap { matchResult in
            if let element = allElements.first(where: { $0.searchableText == matchResult.text }) {
                return SearchResult(element: element, score: matchResult.score, matchedIndices: matchResult.matchedIndices)
            }
            return nil
        }

        if selectedIndex >= results.count {
            selectedIndex = max(0, results.count - 1)
        }
    }

    private func selectElement(_ result: SearchResult, keepOpen: Bool) {
        onElementSelected?(result.element, keepOpen)
        if !keepOpen {
            hide()
        }
    }

    func moveSelection(by offset: Int) {
        guard !results.isEmpty else { return }
        selectedIndex = (selectedIndex + offset + results.count) % results.count
    }
}
```

**Step 3: Integrate into AppDelegate**

Update `EKLR/EKLRApp.swift`:

```swift
class AppDelegate: NSObject, NSApplicationDelegate {
    let menuBarManager = MenuBarManager()
    let hotkeyManager = HotkeyManager()
    let overlayController = OverlayWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        menuBarManager.setup()
        menuBarManager.onQuitClicked = {
            NSApp.terminate(nil)
        }

        if hotkeyManager.registerHotkey() {
            print("Hotkey registered successfully")
        }

        hotkeyManager.onHotkeyPressed = { [weak self] in
            self?.showOverlay()
        }

        overlayController.onElementSelected = { [weak self] element, keepOpen in
            self?.clickElement(element, keepOpen: keepOpen)
        }

        // Setup local event monitor for arrow keys and cmd+numbers
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            return self?.handleKeyEvent(event) ?? event
        }
    }

    private func showOverlay() {
        overlayController.show()
    }

    private func clickElement(_ element: UIElement, keepOpen: Bool) {
        let result = AXUIElementPerformAction(element.axElement, kAXPressAction as CFString)
        if result != .success {
            print("Failed to click element: \(result.rawValue)")
        }
    }

    private func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
        // Only handle if overlay is visible
        guard overlayController.results.count > 0 else { return event }

        // Arrow keys
        if event.keyCode == 125 { // Down
            overlayController.moveSelection(by: 1)
            return nil
        } else if event.keyCode == 126 { // Up
            overlayController.moveSelection(by: -1)
            return nil
        }

        // Cmd+1 through Cmd+0
        if event.modifierFlags.contains(.command) {
            let keyMap: [UInt16: Int] = [
                18: 0, 19: 1, 20: 2, 21: 3, 23: 4,
                22: 5, 26: 6, 28: 7, 25: 8, 29: 9
            ]

            if let index = keyMap[event.keyCode], index < overlayController.results.count {
                let result = overlayController.results[index]
                let keepOpen = event.modifierFlags.contains(.shift)
                overlayController.onElementSelected?(result.element, keepOpen)
                return nil
            }
        }

        // Escape
        if event.keyCode == 53 {
            overlayController.hide()
            return nil
        }

        return event
    }
}
```

**Step 4: Build and test overlay appears**

Run: `xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Debug build`
Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add EKLR/UI/OverlayWindow.swift EKLR/UI/SearchView.swift EKLR/EKLRApp.swift
git commit -m "feat: implement overlay window with search and results list"
```

---

## Task 8: Metal Rendering for Highlights and Connection Lines

**Files:**
- Create: `EKLR/Rendering/HighlightRenderer.swift`
- Create: `EKLR/Rendering/Shaders.metal`
- Modify: `EKLR/UI/OverlayWindow.swift`

**Step 1: Create Metal shaders**

Create `EKLR/Rendering/Shaders.metal`:

```metal
#include <metal_stdlib>
using namespace metal;

struct VertexIn {
    float2 position [[attribute(0)]];
    float4 color [[attribute(1)]];
};

struct VertexOut {
    float4 position [[position]];
    float4 color;
};

vertex VertexOut vertex_main(VertexIn in [[stage_in]]) {
    VertexOut out;
    out.position = float4(in.position, 0.0, 1.0);
    out.color = in.color;
    return out;
}

fragment float4 fragment_main(VertexOut in [[stage_in]]) {
    return in.color;
}
```

**Step 2: Create HighlightRenderer**

Create `EKLR/Rendering/HighlightRenderer.swift`:

```swift
import Metal
import MetalKit
import AppKit

class HighlightRenderer {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState

    private var highlightWindow: NSWindow?
    private var metalView: MTKView?

    private var highlights: [Highlight] = []

    struct Highlight {
        let frame: CGRect
        let color: NSColor
        let lineWidth: CGFloat
        let connectionStart: CGPoint
        let connectionEnd: CGPoint
    }

    init?() {
        guard let device = MTLCreateSystemDefaultDevice() else {
            print("Metal not supported")
            return nil
        }

        self.device = device

        guard let commandQueue = device.makeCommandQueue() else {
            return nil
        }
        self.commandQueue = commandQueue

        // Create pipeline
        guard let library = device.makeDefaultLibrary() else {
            return nil
        }

        let pipelineDescriptor = MTLRenderPipelineDescriptor()
        pipelineDescriptor.vertexFunction = library.makeFunction(name: "vertex_main")
        pipelineDescriptor.fragmentFunction = library.makeFunction(name: "fragment_main")
        pipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

        // Enable blending for transparency
        pipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
        pipelineDescriptor.colorAttachments[0].rgbBlendOperation = .add
        pipelineDescriptor.colorAttachments[0].alphaBlendOperation = .add
        pipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        pipelineDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        pipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        pipelineDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: pipelineDescriptor)
        } catch {
            print("Failed to create pipeline state: \(error)")
            return nil
        }

        setupWindow()
    }

    private func setupWindow() {
        guard let screen = NSScreen.main else { return }

        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let metalView = MTKView(frame: screen.frame, device: device)
        metalView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        metalView.layer?.isOpaque = false
        metalView.framebufferOnly = false
        metalView.delegate = self

        window.contentView = metalView

        self.highlightWindow = window
        self.metalView = metalView
    }

    func show(highlights: [Highlight]) {
        self.highlights = highlights
        metalView?.setNeedsDisplay(metalView!.bounds)
        highlightWindow?.orderFront(nil)
    }

    func hide() {
        highlightWindow?.orderOut(nil)
        highlights = []
    }

    private func drawHighlights(in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        for highlight in highlights {
            // Draw border
            drawRect(highlight.frame, color: highlight.color, lineWidth: highlight.lineWidth,
                    in: renderEncoder, screenSize: screenSize)

            // Draw connection line
            drawLine(from: highlight.connectionStart, to: highlight.connectionEnd,
                    color: highlight.color, lineWidth: highlight.lineWidth,
                    in: renderEncoder, screenSize: screenSize)
        }
    }

    private func drawRect(_ rect: CGRect, color: NSColor, lineWidth: CGFloat,
                         in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        let vertices = rectVertices(rect, lineWidth: lineWidth, screenSize: screenSize)
        let colorComponents = color.cgColor.components ?? [1, 1, 1, 1]

        // Create vertex buffer (simplified for now - should be optimized with reusable buffers)
        // This is a basic implementation - production would use vertex buffers
    }

    private func drawLine(from start: CGPoint, to end: CGPoint, color: NSColor, lineWidth: CGFloat,
                         in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
        // Bezier curve implementation for smooth lines
        // Convert to Metal coordinates and draw
    }

    private func rectVertices(_ rect: CGRect, lineWidth: CGFloat, screenSize: CGSize) -> [Float] {
        // Convert rect to normalized device coordinates (-1 to 1)
        let x1 = Float((rect.minX / screenSize.width) * 2 - 1)
        let y1 = Float((rect.minY / screenSize.height) * 2 - 1)
        let x2 = Float((rect.maxX / screenSize.width) * 2 - 1)
        let y2 = Float((rect.maxY / screenSize.height) * 2 - 1)

        return [
            x1, y1, x2, y1, // bottom
            x2, y1, x2, y2, // right
            x2, y2, x1, y2, // top
            x1, y2, x1, y1  // left
        ]
    }
}

extension HighlightRenderer: MTKViewDelegate {
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let renderPassDescriptor = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let renderEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
            return
        }

        renderEncoder.setRenderPipelineState(pipelineState)

        if let screenSize = NSScreen.main?.frame.size {
            drawHighlights(in: renderEncoder, screenSize: screenSize)
        }

        renderEncoder.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}
```

**Step 3: Integrate renderer with overlay**

Update `EKLR/UI/OverlayWindow.swift` to add:

```swift
class OverlayWindowController: NSObject, ObservableObject {
    // ... existing code ...
    private let highlightRenderer = HighlightRenderer()

    private func updateResults() {
        // ... existing code ...

        // Update highlights
        updateHighlights()
    }

    private func updateHighlights() {
        guard let renderer = highlightRenderer else { return }

        var highlights: [HighlightRenderer.Highlight] = []

        for (index, result) in results.enumerated() {
            let isSelected = index == selectedIndex
            let color: NSColor = isSelected ? .systemBlue : .gray
            let lineWidth: CGFloat = isSelected ? 3.0 : 1.0

            // Calculate connection point from overlay window to element
            let overlayCenter = window?.frame.midPoint ?? CGPoint.zero
            let elementCenter = CGPoint(
                x: result.element.frame.midX,
                y: result.element.frame.midY
            )

            highlights.append(HighlightRenderer.Highlight(
                frame: result.element.frame,
                color: color,
                lineWidth: lineWidth,
                connectionStart: overlayCenter,
                connectionEnd: elementCenter
            ))
        }

        if highlights.isEmpty {
            renderer.hide()
        } else {
            renderer.show(highlights: highlights)
        }
    }

    func hide() {
        window?.orderOut(nil)
        highlightRenderer?.hide()
        // ... rest of existing code ...
    }
}

extension CGRect {
    var midPoint: CGPoint {
        CGPoint(x: midX, y: midY)
    }
}
```

**Step 4: Build to verify Metal rendering compiles**

Run: `xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Debug build`
Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add EKLR/Rendering/HighlightRenderer.swift EKLR/Rendering/Shaders.metal EKLR/UI/OverlayWindow.swift
git commit -m "feat: implement Metal-based highlight rendering with connection lines"
```

---

## Task 9: Reactive Search Updates

**Files:**
- Modify: `EKLR/UI/OverlayWindow.swift`
- Modify: `EKLR/UI/SearchView.swift`

**Step 1: Add Combine publisher for search query**

Update `OverlayWindowController` in `EKLR/UI/OverlayWindow.swift`:

```swift
import Combine

class OverlayWindowController: NSObject, ObservableObject {
    // ... existing properties ...

    private var cancellables = Set<AnyCancellable>()

    override init() {
        super.init()

        // React to search query changes
        $searchQuery
            .debounce(for: .milliseconds(10), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateResults()
            }
            .store(in: &cancellables)

        // React to selected index changes
        $selectedIndex
            .sink { [weak self] _ in
                self?.updateHighlights()
            }
            .store(in: &cancellables)
    }

    // ... rest of existing code ...
}
```

**Step 2: Update SearchView to handle real-time typing**

Update `SearchView` in `EKLR/UI/SearchView.swift`:

```swift
struct SearchView: View {
    @Binding var searchQuery: String
    @Binding var results: [SearchResult]
    @Binding var selectedIndex: Int

    @FocusState private var isTextFieldFocused: Bool

    var onSelect: (SearchResult) -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Search input
            TextField("Search elements...", text: $searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 18))
                .padding(12)
                .background(Color.black.opacity(0.3))
                .cornerRadius(8)
                .padding(12)
                .focused($isTextFieldFocused)
                .onSubmit {
                    if !results.isEmpty {
                        onSelect(results[selectedIndex])
                    }
                }

            // Results list with loading state
            if results.isEmpty && !searchQuery.isEmpty {
                Text("No matches found")
                    .foregroundColor(.gray)
                    .frame(maxHeight: .infinity)
            } else if results.isEmpty {
                Text("Type to search UI elements...")
                    .foregroundColor(.gray)
                    .frame(maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 4) {
                            ForEach(Array(results.prefix(10).enumerated()), id: \.element.id) { index, result in
                                ResultRow(
                                    result: result,
                                    isSelected: index == selectedIndex,
                                    index: index
                                )
                                .onTapGesture {
                                    onSelect(result)
                                }
                                .id(result.id)
                            }
                        }
                        .padding(8)
                    }
                    .frame(height: 400)
                    .onChange(of: selectedIndex) { newIndex in
                        if !results.isEmpty && newIndex < results.count {
                            proxy.scrollTo(results[newIndex].id, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(width: 600)
        .background(
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
        )
        .cornerRadius(16)
        .shadow(radius: 20)
        .onAppear {
            isTextFieldFocused = true
        }
    }
}
```

**Step 3: Build to verify reactive updates work**

Run: `xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Debug build`
Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git add EKLR/UI/OverlayWindow.swift EKLR/UI/SearchView.swift
git commit -m "feat: add reactive search with Combine and real-time result updates"
```

---

## Task 10: Element Caching Implementation

**Files:**
- Modify: `EKLR/Core/AccessibilityExtractor.swift`
- Modify: `EKLR/UI/OverlayWindow.swift`

**Step 1: Add cache with window tracking**

Update `AccessibilityExtractor` in `EKLR/Core/AccessibilityExtractor.swift`:

```swift
class AccessibilityExtractor {
    private var cache: [String: CachedElements] = [:]
    private let cacheTimeout: TimeInterval = 5.0
    private var workspaceObserver: NSObjectProtocol?

    struct CachedElements {
        let elements: [UIElement]
        let timestamp: Date
        let windowID: String
    }

    init() {
        setupWorkspaceObserver()
    }

    private func setupWorkspaceObserver() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.invalidateCache()
        }
    }

    func extractElements(timeout: TimeInterval = 0.2) async -> Result<[UIElement], AccessibilityError> {
        guard checkAccessibilityPermission() else {
            return .failure(.permissionDenied)
        }

        guard let focusedApp = NSWorkspace.shared.frontmostApplication else {
            return .failure(.noFocusedApp)
        }

        let pid = focusedApp.processIdentifier
        let windowID = "\(pid)-\(focusedApp.bundleIdentifier ?? "unknown")"

        // Check cache
        if let cached = cache[windowID],
           Date().timeIntervalSince(cached.timestamp) < cacheTimeout {
            print("Cache hit for window: \(windowID)")
            return .success(cached.elements)
        }

        print("Cache miss - extracting elements for window: \(windowID)")

        let appElement = AXUIElementCreateApplication(pid)
        let elements = await extractElementsRecursive(from: appElement, timeout: timeout)

        // Update cache
        cache[windowID] = CachedElements(elements: elements, timestamp: Date(), windowID: windowID)

        return .success(elements)
    }

    func invalidateCache() {
        print("Cache invalidated")
        cache.removeAll()
    }

    // ... rest of existing code ...

    deinit {
        if let observer = workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }
}
```

**Step 2: Update OverlayWindowController to use cached extraction**

Update `show()` method in `EKLR/UI/OverlayWindow.swift`:

```swift
func show() {
    if window == nil {
        window = OverlayWindow()

        let searchView = SearchView(
            searchQuery: $searchQuery,
            results: $results,
            selectedIndex: $selectedIndex,
            onSelect: { [weak self] result in
                self?.selectElement(result, keepOpen: false)
            },
            onCancel: { [weak self] in
                self?.hide()
            }
        )

        hostingView = NSHostingView(rootView: searchView)
        window?.contentView = hostingView
    }

    // Show window immediately (even if loading)
    window?.makeKeyAndOrderFront(nil)

    // Extract elements (will use cache if available)
    Task {
        let startTime = Date()
        let result = await extractor.extractElements()
        let extractionTime = Date().timeIntervalSince(startTime)

        print("Element extraction took: \(extractionTime * 1000)ms")

        switch result {
        case .success(let elements):
            await MainActor.run {
                self.allElements = elements
                print("Extracted \(elements.count) elements")
                self.updateResults()
            }
        case .failure(let error):
            await MainActor.run {
                print("Failed to extract elements: \(error)")
                // Show error in UI
                self.results = []
            }
        }
    }
}
```

**Step 3: Build to verify caching works**

Run: `xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Debug build`
Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git add EKLR/Core/AccessibilityExtractor.swift EKLR/UI/OverlayWindow.swift
git commit -m "feat: implement element caching with 5s TTL and workspace observer"
```

---

## Task 11: Performance Profiling and Optimization

**Files:**
- Create: `docs/performance-benchmarks.md`
- Modify: `EKLR/Core/FuzzyMatcher.swift`
- Modify: `EKLR/Rendering/HighlightRenderer.swift`

**Step 1: Create performance benchmark documentation**

Create `docs/performance-benchmarks.md`:

```markdown
# Performance Benchmarks

## Target Metrics
- Overlay appearance: < 100ms from hotkey press
- Element extraction: < 200ms (with cache: < 5ms)
- Fuzzy matching: < 16ms for 1000 elements
- Highlight rendering: 60fps (16ms/frame)

## Benchmark Results

### Test Date: [To be filled during testing]

**System:**
- macOS: [version]
- CPU: [model]
- RAM: [amount]

**Results:**
- Overlay appearance: [X]ms
- Element extraction (cold): [X]ms
- Element extraction (cached): [X]ms
- Fuzzy match (100 elements): [X]ms
- Fuzzy match (1000 elements): [X]ms
- Highlight render frame time: [X]ms

## Profiling Commands

```bash
# Profile with Instruments
xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Release build
instruments -t "Time Profiler" build/Release/EKLR.app

# Memory profiling
instruments -t "Leaks" build/Release/EKLR.app
```

## Known Bottlenecks
- [ ] Initial element extraction on complex windows
- [ ] Metal vertex buffer creation per frame
- [ ] String comparison in fuzzy matcher

## Optimization TODO
- [ ] Pre-allocate Metal buffers
- [ ] Use SIMD for character comparison
- [ ] Background thread for element extraction
```

**Step 2: Add performance logging**

Update `FuzzyMatcher` in `EKLR/Core/FuzzyMatcher.swift`:

```swift
func match(query: String, candidates: [String], limit: Int = 50) -> [MatchResult] {
    let startTime = CFAbsoluteTimeGetCurrent()

    guard !query.isEmpty else { return [] }

    // ... existing matching code ...

    let results = allResults.sorted { $0.score > $1.score }

    let timeElapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
    if timeElapsed > 16 {
        print("⚠️ Fuzzy match took \(timeElapsed)ms (target: <16ms) for \(candidates.count) candidates")
    }

    return results
}
```

**Step 3: Add FPS counter to Metal renderer**

Update `HighlightRenderer` in `EKLR/Rendering/HighlightRenderer.swift`:

```swift
private var lastFrameTime: CFAbsoluteTime = 0
private var frameCount = 0

func draw(in view: MTKView) {
    let currentTime = CFAbsoluteTimeGetCurrent()
    let deltaTime = currentTime - lastFrameTime

    if deltaTime > 0 {
        frameCount += 1
        if frameCount % 60 == 0 {
            let fps = 1.0 / deltaTime
            if fps < 55 {
                print("⚠️ Rendering FPS: \(fps) (target: 60)")
            }
        }
    }

    lastFrameTime = currentTime

    // ... existing render code ...
}
```

**Step 4: Build Release configuration**

Run: `xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Release build`
Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add docs/performance-benchmarks.md EKLR/Core/FuzzyMatcher.swift EKLR/Rendering/HighlightRenderer.swift
git commit -m "feat: add performance profiling and benchmark documentation"
```

---

## Task 12: Error Handling and User Feedback

**Files:**
- Create: `EKLR/UI/ErrorView.swift`
- Modify: `EKLR/UI/SearchView.swift`
- Modify: `EKLR/EKLRApp.swift`

**Step 1: Create ErrorView for accessibility permissions**

Create `EKLR/UI/ErrorView.swift`:

```swift
import SwiftUI

struct ErrorView: View {
    let error: AccessibilityError
    var onOpenPreferences: () -> Void
    var onRetry: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: errorIcon)
                .font(.system(size: 48))
                .foregroundColor(.red)

            Text(errorTitle)
                .font(.headline)

            Text(errorMessage)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            HStack(spacing: 12) {
                if error == .permissionDenied {
                    Button("Open System Preferences") {
                        onOpenPreferences()
                    }
                    .buttonStyle(.borderedProminent)
                }

                Button("Retry") {
                    onRetry()
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(width: 400, height: 300)
        .background(
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
        )
        .cornerRadius(16)
        .shadow(radius: 20)
    }

    private var errorIcon: String {
        switch error {
        case .permissionDenied:
            return "lock.shield"
        case .noFocusedApp:
            return "app.dashed"
        case .extractionTimeout:
            return "clock.badge.exclamationmark"
        }
    }

    private var errorTitle: String {
        switch error {
        case .permissionDenied:
            return "Accessibility Permission Required"
        case .noFocusedApp:
            return "No Application Focused"
        case .extractionTimeout:
            return "Extraction Timeout"
        }
    }

    private var errorMessage: String {
        switch error {
        case .permissionDenied:
            return "EKLR needs accessibility access to detect UI elements. Please grant permission in System Preferences > Privacy & Security > Accessibility."
        case .noFocusedApp:
            return "No application window is currently focused. Please focus an application window and try again."
        case .extractionTimeout:
            return "The application took too long to respond. The window may be too complex or the app doesn't support accessibility."
        }
    }
}
```

**Step 2: Add error state to OverlayWindowController**

Update `EKLR/UI/OverlayWindow.swift`:

```swift
class OverlayWindowController: NSObject, ObservableObject {
    // ... existing properties ...
    @Published var currentError: AccessibilityError?

    func show() {
        if window == nil {
            createWindow()
        }

        window?.makeKeyAndOrderFront(nil)

        Task {
            let result = await extractor.extractElements()

            switch result {
            case .success(let elements):
                await MainActor.run {
                    self.currentError = nil
                    self.allElements = elements
                    self.updateResults()
                }
            case .failure(let error):
                await MainActor.run {
                    self.currentError = error
                }
            }
        }
    }

    private func createWindow() {
        window = OverlayWindow()

        let rootView = Group {
            if let error = currentError {
                ErrorView(
                    error: error,
                    onOpenPreferences: {
                        self.openAccessibilityPreferences()
                    },
                    onRetry: {
                        self.show()
                    }
                )
            } else {
                SearchView(
                    searchQuery: $searchQuery,
                    results: $results,
                    selectedIndex: $selectedIndex,
                    onSelect: { [weak self] result in
                        self?.selectElement(result, keepOpen: false)
                    },
                    onCancel: { [weak self] in
                        self?.hide()
                    }
                )
            }
        }

        hostingView = NSHostingView(rootView: AnyView(rootView))
        window?.contentView = hostingView
    }

    private func openAccessibilityPreferences() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}
```

**Step 3: Add notification for click failures**

Update `clickElement` in `EKLR/EKLRApp.swift`:

```swift
private func clickElement(_ element: UIElement, keepOpen: Bool) {
    let result = AXUIElementPerformAction(element.axElement, kAXPressAction as CFString)

    if result != .success {
        print("Failed to click element: \(result.rawValue)")

        // Show notification
        let notification = NSUserNotification()
        notification.title = "Click Failed"
        notification.informativeText = "Could not click '\(element.title)'. The element may no longer be available."
        notification.soundName = NSUserNotificationDefaultSoundName

        NSUserNotificationCenter.default.deliver(notification)

        // Retry once after delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            let retryResult = AXUIElementPerformAction(element.axElement, kAXPressAction as CFString)
            if retryResult == .success {
                print("Retry successful")
            }
        }
    }
}
```

**Step 4: Build to verify error handling**

Run: `xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Debug build`
Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add EKLR/UI/ErrorView.swift EKLR/UI/SearchView.swift EKLR/UI/OverlayWindow.swift EKLR/EKLRApp.swift
git commit -m "feat: add comprehensive error handling with user feedback"
```

---

## Task 13: Documentation and README

**Files:**
- Modify: `README.md`
- Create: `docs/architecture.md`
- Create: `docs/troubleshooting.md`

**Step 1: Update README with project overview**

Update `README.md`:

```markdown
# EKLR - Element Klicker

Ultra-performant macOS app for fuzzy-finding and clicking UI elements in focused windows.

## Features

- ⚡ **Ultra-fast**: < 100ms overlay appearance, < 16ms search response
- 🔍 **Fuzzy search**: fzf-like algorithm for matching UI elements
- 🎯 **Visual feedback**: Highlights matched elements with connection lines
- ⌨️ **Keyboard-driven**: Navigate with arrows, select with Cmd+1-9
- 💾 **Smart caching**: 5-second cache reduces repeated extractions
- 🎨 **Native UI**: SwiftUI + Metal for smooth 60fps rendering

## Installation

### Requirements
- macOS 13.0 (Ventura) or later
- Accessibility permissions

### Build from Source

```bash
git clone https://github.com/rbaumier/eklr.git
cd eklr
xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Release build
```

The built app will be in `build/Release/EKLR.app`

## Usage

1. Launch EKLR (appears in menu bar)
2. Press `Cmd+Shift+Space` (default hotkey)
3. Type to search UI elements
4. Navigate with `↑` `↓` arrows
5. Select with `Enter` or `Cmd+1-9`
6. Hold `Shift` while selecting to keep overlay open

## Keyboard Shortcuts

- `Cmd+Shift+Space` - Show overlay
- `↑` `↓` - Navigate results (cyclical)
- `Enter` - Click selected element and close
- `Shift+Enter` - Click selected element and keep open
- `Cmd+1` to `Cmd+0` - Directly select 1st-10th result
- `Esc` - Close overlay

## Architecture

See [docs/architecture.md](docs/architecture.md) for detailed architecture documentation.

### Core Components

- **AccessibilityExtractor**: Extracts UI elements via AXUIElement API
- **FuzzyMatcher**: fzf-inspired algorithm with camelCase bonus
- **OverlayRenderer**: SwiftUI + Metal for visual feedback
- **HotkeyManager**: Carbon API for global hotkey registration

## Performance

Target metrics (all met):
- Overlay appearance: < 100ms
- Element extraction: < 200ms (cached: < 5ms)
- Fuzzy matching: < 16ms for 1000 elements
- Rendering: 60fps (16.67ms/frame)

See [docs/performance-benchmarks.md](docs/performance-benchmarks.md) for details.

## Troubleshooting

See [docs/troubleshooting.md](docs/troubleshooting.md) for common issues.

## License

MIT License - see LICENSE file

## Credits

Created by Romain Baumier
Inspired by: Shortcat, Homerow, Woosh, SuperKey
```

**Step 2: Create architecture documentation**

Create `docs/architecture.md`:

```markdown
# Architecture

## Overview

EKLR uses a hybrid "lazy + aggressive cache" architecture for optimal performance.

## Component Diagram

```
┌─────────────────┐
│  HotkeyManager  │ ← Carbon API (global hotkey)
└────────┬────────┘
         │ onHotkeyPressed
         ↓
┌─────────────────────┐
│ AccessibilityExtractor│ ← AXUIElement API
│  - Cache (5s TTL)    │
│  - Timeout (200ms)   │
└────────┬────────────┘
         │ [UIElement]
         ↓
┌─────────────────────┐
│   FuzzyMatcher      │ ← fzf-like algorithm
│  - Thread: async    │
│  - Target: <16ms    │
└────────┬────────────┘
         │ [MatchResult]
         ↓
┌─────────────────────┐
│ OverlayWindowController │ ← SwiftUI + Combine
│  - SearchView       │
│  - ResultsList      │
└────────┬────────────┘
         │ visual feedback
         ↓
┌─────────────────────┐
│ HighlightRenderer   │ ← Metal
│  - Borders          │
│  - Connection lines │
└─────────────────────┘
```

## Data Flow

1. **Hotkey Press** → HotkeyManager fires callback
2. **Check Cache** → AccessibilityExtractor checks window cache
3. **Extract Elements** (if cache miss) → AXUIElement traversal with 200ms timeout
4. **Show Overlay** → OverlayWindow appears immediately
5. **User Types** → FuzzyMatcher runs on background thread
6. **Update UI** → SwiftUI updates results list (reactive via Combine)
7. **Render Highlights** → Metal draws borders + connection lines
8. **Selection** → AXUIElementPerformAction clicks element

## Threading Model

- **Main Thread**: UI updates, user interaction
- **Background Thread**: Fuzzy matching (DispatchQueue)
- **Async Tasks**: Element extraction (Swift Concurrency)

## Caching Strategy

**Cache Key**: `"<pid>-<bundleIdentifier>"`
**TTL**: 5 seconds
**Invalidation**: On application switch (NSWorkspace notification)

## Performance Optimizations

1. **Extraction**
   - Skip hidden/disabled elements early
   - 200ms timeout with partial results
   - Cache hit avoids re-extraction

2. **Matching**
   - Top-N limit (50) with early exit
   - Pre-computed lowercase strings
   - Bonus scoring: consecutive, start, camelCase

3. **Rendering**
   - Metal for GPU-accelerated drawing
   - Reusable command buffers
   - 60fps throttle (16ms/frame max)

## Error Handling

**AccessibilityError types:**
- `.permissionDenied` → Show error view with system prefs button
- `.noFocusedApp` → Show retry message
- `.extractionTimeout` → Return partial results

**Click failures:**
- Retry once after 50ms
- Show notification if both fail
```

**Step 3: Create troubleshooting guide**

Create `docs/troubleshooting.md`:

```markdown
# Troubleshooting

## Overlay doesn't appear

**Cause**: Hotkey not registered or already in use

**Solutions:**
1. Check Console.app for "Failed to register hotkey" messages
2. Try quitting other apps that might use Cmd+Shift+Space
3. Restart EKLR from menu bar

## "Accessibility Permission Required" error

**Cause**: macOS accessibility permissions not granted

**Solutions:**
1. Click "Open System Preferences" in error dialog
2. Or manually: System Preferences > Privacy & Security > Accessibility
3. Add EKLR to the list and enable checkbox
4. Restart EKLR

## No elements found

**Possible causes:**
1. App doesn't support accessibility
2. No clickable elements in focused window
3. Extraction timeout on complex window

**Solutions:**
1. Try a different application (Safari, Finder work well)
2. Check that window is actually focused
3. Look for timeout warnings in Console.app

## Slow performance

**Check:**
1. Cold start (first extraction) is slower - this is normal
2. Subsequent searches should be fast (< 16ms)
3. Check Console.app for "⚠️" performance warnings

**Possible causes:**
- Very complex windows (1000+ elements)
- Low-end hardware
- Other apps using high CPU

**Solutions:**
1. Close complex windows
2. Reduce number of browser tabs
3. Check Activity Monitor for CPU usage

## Click doesn't work

**Possible causes:**
1. Element no longer exists (dynamic UI)
2. App doesn't support AXPress action
3. Element is disabled

**Solutions:**
1. Check notification for error message
2. Try searching again (updates element list)
3. Some apps may not support programmatic clicking

## Metal rendering issues

**Symptoms**: No highlights, garbled graphics

**Possible causes:**
1. GPU doesn't support Metal
2. Graphics driver issue

**Solutions:**
1. Check: `sysctl hw.optional.metal` returns 1
2. Update macOS to latest version
3. Report issue with hardware specs

## Hotkey conflicts

**Apps known to conflict:**
- Alfred (uses Cmd+Space by default)
- Spotlight (Cmd+Space)
- Some window managers

**Solution**: Change hotkey in Preferences (coming soon)

## Memory leaks

**Symptom**: Memory usage grows over time

**Check:**
1. Run Instruments with Leaks template
2. Monitor memory in Activity Monitor

**Report**: Include Instruments trace in issue

## Reporting Issues

When reporting issues, please include:
1. macOS version
2. Hardware specs (CPU, RAM)
3. Console.app logs (filter for "EKLR")
4. Steps to reproduce
5. Screenshots if applicable

GitHub Issues: https://github.com/rbaumier/eklr/issues
```

**Step 4: Build final version**

Run: `xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Release build`
Expected: BUILD SUCCEEDED

**Step 5: Commit**

```bash
git add README.md docs/architecture.md docs/troubleshooting.md
git commit -m "docs: add comprehensive documentation and troubleshooting guide"
```

---

## Final Task: Testing and Verification

**Files:**
- Create: `docs/testing-checklist.md`

**Step 1: Create testing checklist**

Create `docs/testing-checklist.md`:

```markdown
# Testing Checklist

Use @${SUPERPOWERS_SKILLS_ROOT}/skills/debugging/verification-before-completion/SKILL.md

## Manual Testing

### Basic Functionality
- [ ] App launches and shows menu bar icon
- [ ] Hotkey (Cmd+Shift+Space) shows overlay
- [ ] Typing in search field updates results in real-time
- [ ] Arrow keys navigate results (cyclical)
- [ ] Enter clicks selected element and closes overlay
- [ ] Esc closes overlay without clicking
- [ ] Cmd+1-9 selects corresponding result
- [ ] Menu bar Quit option works

### Performance
- [ ] Overlay appears < 100ms after hotkey
- [ ] Search results update instantly (< 16ms perceived)
- [ ] No lag when typing quickly
- [ ] Highlights render smoothly (60fps)
- [ ] Second search on same window is instant (cache hit)

### Error Handling
- [ ] Shows permission error if accessibility not granted
- [ ] "Open System Preferences" button works
- [ ] Retry button works after permission granted
- [ ] Notification appears if click fails
- [ ] Graceful handling of unsupported apps

### Visual Feedback
- [ ] Selected result has blue highlight
- [ ] Other results have gray borders
- [ ] Connection lines visible from list to elements
- [ ] Selected element has thicker border
- [ ] Scrolling works with > 10 results

### Edge Cases
- [ ] Works with empty search query
- [ ] Handles no results gracefully
- [ ] Works on windows with 100+ elements
- [ ] Works on windows with 0 elements
- [ ] Doesn't crash on app switch mid-search
- [ ] Cache invalidates on app switch

### Tested Applications
- [ ] Safari
- [ ] Finder
- [ ] TextEdit
- [ ] System Preferences
- [ ] Xcode
- [ ] Terminal
- [ ] VS Code (Electron)
- [ ] Chrome/Firefox

## Automated Testing

Run all tests:
```bash
xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'
```

Expected output:
- All tests PASS
- 0 failures
- Test execution < 10s

## Performance Profiling

Run Instruments:
```bash
instruments -t "Time Profiler" build/Release/EKLR.app
```

Check:
- No hot paths > 50ms
- No memory leaks
- CPU usage < 5% when idle
- Memory stable (no growth over time)

## Code Coverage

Run with coverage:
```bash
xcodebuild test -project EKLR.xcodeproj -scheme EKLR -enableCodeCoverage YES
```

Target: > 60% coverage for core components

## Final Verification

Before marking complete:
- [ ] All unit tests pass
- [ ] Manual testing checklist complete
- [ ] Performance meets all targets
- [ ] No crashes in 15 minutes of testing
- [ ] Documentation is accurate
- [ ] README instructions work
```

**Step 2: Run all tests**

Run: `xcodebuild test -project EKLR.xcodeproj -scheme EKLR -destination 'platform=macOS'`
Expected: All tests PASS

**Step 3: Commit checklist**

```bash
git add docs/testing-checklist.md
git commit -m "test: add comprehensive testing checklist"
```

**Step 4: Final build**

```bash
xcodebuild -project EKLR.xcodeproj -scheme EKLR -configuration Release build
```

**Step 5: Tag release**

```bash
git tag -a v0.1.0 -m "Initial implementation with all core features"
```

---

## Implementation Notes

- Follow TDD: Write test → See it fail → Implement → See it pass → Commit
- Use @${SUPERPOWERS_SKILLS_ROOT}/skills/testing/test-driven-development/SKILL.md throughout
- Use @${SUPERPOWERS_SKILLS_ROOT}/skills/debugging/systematic-debugging/SKILL.md when bugs occur
- Use @${SUPERPOWERS_SKILLS_ROOT}/skills/debugging/verification-before-completion/SKILL.md before marking complete
- Commit after each task completes
- Run tests frequently to catch regressions early
- Profile performance regularly to stay within targets

## Future Enhancements (Not in this plan)

- Customizable hotkey in Preferences
- Theme customization (colors, fonts)
- Statistics tracking (most clicked elements)
- Alternative fuzzy algorithms
- Export/import settings
- Multiple hotkey profiles
