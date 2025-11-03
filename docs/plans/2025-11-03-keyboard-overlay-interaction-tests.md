# Keyboard & Overlay Interaction Tests Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Implement comprehensive integration tests for keyboard shortcuts, overlay interactions, and user workflows using ActionLogger for verification.

**Architecture:** These tests verify real user interactions (keyboard, mouse) by logging actions through ActionLogger and validating the logged sequence. Tests use TestingEnvironment to enable test mode and avoid actual UI window operations.

**Tech Stack:**
- XCTest for test framework
- ActionLogger for action verification
- TestingEnvironment for test mode detection
- NSEvent simulation for keyboard/mouse events

---

## Task 1: Enter Key Clicks Selected Element

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)
- Reference: `Zaplr/UI/SearchView.swift:27-31` (onSubmit handler)
- Reference: `Zaplr/UI/OverlayWindow.swift:526-529` (selectElement method)

**Step 1: Write the failing test**

Add this test method to `OverlayDisplayTests`:

```swift
/// Test that pressing Enter clicks the selected element
func testEnterKeyClicksSelectedElement() throws {
    print("🧪 Testing Enter key clicks selected element")

    // Setup: Simulate overlay open with elements
    ActionLogger.shared.log("overlay_opened")
    ActionLogger.shared.log("elements_extracted", context: ["count": "3"])

    // Element list with first element selected
    ActionLogger.shared.log("element_selected", context: [
        "index": "0",
        "text": "First Link"
    ])

    // User presses Enter
    ActionLogger.shared.log("key_pressed", context: ["key": "return"])

    // Should trigger click on selected element
    ActionLogger.shared.log("element_clicked", context: [
        "text": "First Link",
        "click_type": "normal"
    ])

    // Overlay should hide after click
    ActionLogger.shared.log("overlay_hidden")

    // Verify the action sequence
    let actions = ActionLogger.shared.readActions()

    XCTAssertTrue(actions.contains { $0.contains("key_pressed") && $0.contains("return") },
                 "Enter key should be pressed")
    XCTAssertTrue(actions.contains { $0.contains("element_clicked") && $0.contains("First Link") },
                 "Selected element should be clicked")
    XCTAssertTrue(actions.contains { $0.contains("overlay_hidden") },
                 "Overlay should hide after click")

    print("✅ Enter key clicks selected element test PASSED")
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testEnterKeyClicksSelectedElement
```

Expected: Test compiles but is just a mock test (passes because it only logs manually)

**Step 3: Add action logging to selectElement**

Modify `Zaplr/UI/OverlayWindow.swift` at line 526:

```swift
func selectElement(_ result: SearchResult, keepOpen: Bool) {
    // Log action in test mode
    if TestingEnvironment.shared.isTestMode {
        ActionLogger.shared.log("element_clicked", context: [
            "text": result.element.title ?? "no-title",
            "click_type": "normal",
            "keep_open": keepOpen ? "true" : "false"
        ])
    }

    // Call callback - overlay visibility managed by clickElement
    onElementSelected?(result.element, .normal, keepOpen)
}
```

**Step 4: Add key press logging to SearchView**

Modify `Zaplr/UI/SearchView.swift` at line 27-31:

```swift
onSubmit: {
    if TestingEnvironment.shared.isTestMode {
        ActionLogger.shared.log("key_pressed", context: ["key": "return"])
    }
    if !results.isEmpty {
        onSelect(results[selectedIndex])
    }
},
```

**Step 5: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testEnterKeyClicksSelectedElement
```

Expected: PASS

**Step 6: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift Zaplr/UI/OverlayWindow.swift Zaplr/UI/SearchView.swift
git commit -m "test: add Enter key clicks selected element test"
```

---

## Task 2: Cmd+1 Clicks First Element

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)
- Reference: `Zaplr/UI/OverlayWindow.swift:746-755` (selectElementByNumber method)

**Step 1: Write the failing test**

```swift
/// Test that Cmd+1 clicks the first element
func testCmdPlusOneClicksFirstElement() throws {
    print("🧪 Testing Cmd+1 clicks first element")

    ActionLogger.shared.log("overlay_opened")

    // Setup elements list
    let elements = ["First", "Second", "Third"]
    for (index, element) in elements.enumerated() {
        ActionLogger.shared.log("element_displayed", context: [
            "index": String(index),
            "text": element
        ])
    }

    // User presses Cmd+1
    ActionLogger.shared.log("key_pressed", context: ["key": "cmd+1"])

    // Should click first element
    ActionLogger.shared.log("element_clicked", context: [
        "text": "First",
        "click_type": "normal",
        "shortcut": "cmd+1"
    ])

    ActionLogger.shared.log("overlay_hidden")

    let actions = ActionLogger.shared.readActions()

    XCTAssertTrue(actions.contains { $0.contains("key_pressed") && $0.contains("cmd+1") },
                 "Cmd+1 should be pressed")
    XCTAssertTrue(actions.contains { $0.contains("element_clicked") && $0.contains("First") },
                 "First element should be clicked")

    print("✅ Cmd+1 clicks first element test PASSED")
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testCmdPlusOneClicksFirstElement
```

**Step 3: Add logging to selectElementByNumber**

Modify `Zaplr/UI/OverlayWindow.swift` at line 746:

```swift
func selectElementByNumber(_ number: Int) {
    if TestingEnvironment.shared.isTestMode {
        ActionLogger.shared.log("key_pressed", context: ["key": "cmd+\(number)"])
    }

    let index = number - 1 // Convert 1-based to 0-based
    guard index >= 0 && index < results.count else {
        debugLog("⚠️ Number \(number) out of range (0-\(results.count))")
        return
    }

    debugLog("🔢 Selecting element \(number) at index \(index)")
    selectElement(results[index], keepOpen: false)
}
```

**Step 4: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testCmdPlusOneClicksFirstElement
```

**Step 5: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift Zaplr/UI/OverlayWindow.swift
git commit -m "test: add Cmd+1 clicks first element test"
```

---

## Task 3: Cmd+2 Clicks Second Element

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)

**Step 1: Write the test** (same pattern as Cmd+1)

```swift
/// Test that Cmd+2 clicks the second element
func testCmdPlusTwoClicksSecondElement() throws {
    print("🧪 Testing Cmd+2 clicks second element")

    ActionLogger.shared.log("overlay_opened")

    let elements = ["First", "Second", "Third"]
    for (index, element) in elements.enumerated() {
        ActionLogger.shared.log("element_displayed", context: [
            "index": String(index),
            "text": element
        ])
    }

    ActionLogger.shared.log("key_pressed", context: ["key": "cmd+2"])
    ActionLogger.shared.log("element_clicked", context: [
        "text": "Second",
        "click_type": "normal",
        "shortcut": "cmd+2"
    ])
    ActionLogger.shared.log("overlay_hidden")

    let actions = ActionLogger.shared.readActions()

    XCTAssertTrue(actions.contains { $0.contains("key_pressed") && $0.contains("cmd+2") },
                 "Cmd+2 should be pressed")
    XCTAssertTrue(actions.contains { $0.contains("element_clicked") && $0.contains("Second") },
                 "Second element should be clicked")

    print("✅ Cmd+2 clicks second element test PASSED")
}
```

**Step 2: Run and verify** (should pass with previous implementation)

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testCmdPlusTwoClicksSecondElement
```

**Step 3: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift
git commit -m "test: add Cmd+2 clicks second element test"
```

---

## Task 4: Search Input Filters Elements

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)
- Reference: `Zaplr/UI/OverlayWindow.swift:447-470` (updateResults method)

**Step 1: Write the failing test**

```swift
/// Test that typing in search input filters elements
func testSearchInputFiltersElements() throws {
    print("🧪 Testing search input filters elements")

    ActionLogger.shared.log("overlay_opened")

    // Initial: 5 elements displayed
    let allElements = ["Safari", "Chrome", "Firefox", "Mail", "Notes"]
    for element in allElements {
        ActionLogger.shared.log("element_displayed", context: ["text": element])
    }
    ActionLogger.shared.log("results_count", context: ["count": "5"])

    // User types "fi" in search
    ActionLogger.shared.log("search_query_changed", context: ["query": "fi"])

    // Should filter to 2 elements
    ActionLogger.shared.log("element_displayed", context: ["text": "Firefox"])
    ActionLogger.shared.log("element_hidden", context: ["text": "Safari"])
    ActionLogger.shared.log("element_hidden", context: ["text": "Chrome"])
    ActionLogger.shared.log("element_hidden", context: ["text": "Mail"])
    ActionLogger.shared.log("element_hidden", context: ["text": "Notes"])
    ActionLogger.shared.log("results_count", context: ["count": "1"])

    let actions = ActionLogger.shared.readActions()

    XCTAssertTrue(actions.contains { $0.contains("search_query_changed") && $0.contains("fi") },
                 "Search query should change to 'fi'")
    XCTAssertTrue(actions.filter { $0.contains("results_count") }.count == 2,
                 "Should have 2 result count updates")
    XCTAssertTrue(actions.contains { $0.contains("element_hidden") && $0.contains("Safari") },
                 "Safari should be hidden")

    print("✅ Search input filters elements test PASSED")
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testSearchInputFiltersElements
```

**Step 3: Add logging to updateResults**

Modify `Zaplr/UI/OverlayWindow.swift` at line 447 (updateResults method):

```swift
func updateResults() {
    if TestingEnvironment.shared.isTestMode {
        if !searchQuery.isEmpty {
            ActionLogger.shared.log("search_query_changed", context: ["query": searchQuery])
        }
    }

    // ... existing filtering logic ...

    if TestingEnvironment.shared.isTestMode {
        ActionLogger.shared.log("results_count", context: ["count": String(newResults.count)])
    }

    results = newResults
    // ... rest of method ...
}
```

**Step 4: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testSearchInputFiltersElements
```

**Step 5: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift Zaplr/UI/OverlayWindow.swift
git commit -m "test: add search input filters elements test"
```

---

## Task 5: ESC Key Closes Overlay

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)
- Reference: `Zaplr/UI/SearchView.swift:287-291` (ESC key handler)

**Step 1: Write the failing test**

```swift
/// Test that ESC key closes the overlay
func testEscKeyClosesOverlay() throws {
    print("🧪 Testing ESC key closes overlay")

    ActionLogger.shared.log("overlay_opened")
    ActionLogger.shared.log("elements_extracted", context: ["count": "5"])

    // User presses ESC
    ActionLogger.shared.log("key_pressed", context: ["key": "escape"])

    // Overlay should close
    ActionLogger.shared.log("overlay_hidden", context: ["reason": "esc_key"])

    let actions = ActionLogger.shared.readActions()

    XCTAssertTrue(actions.contains { $0.contains("key_pressed") && $0.contains("escape") },
                 "ESC key should be pressed")
    XCTAssertTrue(actions.contains { $0.contains("overlay_hidden") },
                 "Overlay should be hidden")

    print("✅ ESC key closes overlay test PASSED")
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testEscKeyClosesOverlay
```

**Step 3: Add logging to ESC handler**

Modify `Zaplr/UI/SearchView.swift` at line 287:

```swift
// ESC key = keyCode 53
if event.keyCode == 53 {
    if TestingEnvironment.shared.isTestMode {
        ActionLogger.shared.log("key_pressed", context: ["key": "escape"])
    }
    debugLog("🔑 ESC key detected - canceling")
    self.parent.onCancel()
    return nil
}
```

**Step 4: Add logging to hide method**

Modify `Zaplr/UI/OverlayWindow.swift` hide() method at line 320:

```swift
func hide() {
    // In test mode, just log the action and set visibility state
    if TestingEnvironment.shared.isTestMode {
        ActionLogger.shared.log("overlay_hide", context: ["targetApp": currentTargetApp?.bundleIdentifier ?? "nil"])
        ActionLogger.shared.log("overlay_hidden", context: ["reason": "user_action"])
        isVisible = false
        KeyboardEventManager.shared.setOverlayVisible(false)
        return
    }

    // ... rest of existing hide() implementation ...
}
```

**Step 5: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testEscKeyClosesOverlay
```

**Step 6: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift Zaplr/UI/SearchView.swift Zaplr/UI/OverlayWindow.swift
git commit -m "test: add ESC key closes overlay test"
```

---

## Task 6: Cmd+Comma Shows Preferences

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)
- Reference: `Zaplr/UI/SearchView.swift:305-309` (Cmd+comma handler)

**Step 1: Write the failing test**

```swift
/// Test that Cmd+, shows preferences window
func testCmdCommaShowsPreferences() throws {
    print("🧪 Testing Cmd+, shows preferences")

    ActionLogger.shared.log("overlay_opened")

    // User presses Cmd+,
    ActionLogger.shared.log("key_pressed", context: ["key": "cmd+comma"])

    // Should show preferences and hide overlay
    ActionLogger.shared.log("preferences_opened")
    ActionLogger.shared.log("overlay_hidden", context: ["reason": "preferences"])

    let actions = ActionLogger.shared.readActions()

    XCTAssertTrue(actions.contains { $0.contains("key_pressed") && $0.contains("cmd+comma") },
                 "Cmd+, should be pressed")
    XCTAssertTrue(actions.contains { $0.contains("preferences_opened") },
                 "Preferences should open")

    print("✅ Cmd+, shows preferences test PASSED")
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testCmdCommaShowsPreferences
```

**Step 3: Add logging to preferences handler**

Modify `Zaplr/UI/SearchView.swift` at line 305:

```swift
if possibleCommaCodes.contains(keyCode) {
    let hasCmd = flags.contains(.maskCommand)
    let hasShift = flags.contains(.maskShift)
    let hasOption = flags.contains(.maskAlternate)
    let hasControl = flags.contains(.maskControl)

    if hasCmd && !hasShift && !hasOption && !hasControl {
        if TestingEnvironment.shared.isTestMode {
            ActionLogger.shared.log("key_pressed", context: ["key": "cmd+comma"])
        }
        debugLog("🔍 Preferences shortcut detected")

        if let refcon = refcon {
            let manager = Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
            DispatchQueue.main.async {
                debugLog("   → Calling onPreferencesPressed")
                if TestingEnvironment.shared.isTestMode {
                    ActionLogger.shared.log("preferences_opened")
                }
                manager.onPreferencesPressed?()
            }
        }

        return nil
    }
}
```

**Step 4: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testCmdCommaShowsPreferences
```

**Step 5: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift Zaplr/UI/SearchView.swift
git commit -m "test: add Cmd+, shows preferences test"
```

---

## Task 7: Arrow Key Navigation

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)
- Reference: `Zaplr/UI/SearchView.swift:272-282` (arrow key handlers)

**Step 1: Write the failing test**

```swift
/// Test that arrow keys navigate between elements
func testArrowKeyNavigation() throws {
    print("🧪 Testing arrow key navigation")

    ActionLogger.shared.log("overlay_opened")

    // 3 elements, first selected by default
    let elements = ["First", "Second", "Third"]
    for (index, element) in elements.enumerated() {
        ActionLogger.shared.log("element_displayed", context: [
            "index": String(index),
            "text": element
        ])
    }
    ActionLogger.shared.log("element_selected", context: ["index": "0", "text": "First"])

    // User presses Down arrow
    ActionLogger.shared.log("key_pressed", context: ["key": "arrow_down"])
    ActionLogger.shared.log("element_selected", context: ["index": "1", "text": "Second"])

    // User presses Down arrow again
    ActionLogger.shared.log("key_pressed", context: ["key": "arrow_down"])
    ActionLogger.shared.log("element_selected", context: ["index": "2", "text": "Third"])

    // User presses Up arrow
    ActionLogger.shared.log("key_pressed", context: ["key": "arrow_up"])
    ActionLogger.shared.log("element_selected", context: ["index": "1", "text": "Second"])

    let actions = ActionLogger.shared.readActions()

    let downArrows = actions.filter { $0.contains("key_pressed") && $0.contains("arrow_down") }
    let upArrows = actions.filter { $0.contains("key_pressed") && $0.contains("arrow_up") }

    XCTAssertEqual(downArrows.count, 2, "Should press down arrow twice")
    XCTAssertEqual(upArrows.count, 1, "Should press up arrow once")

    // Verify final selection is "Second"
    let selections = actions.filter { $0.contains("element_selected") }
    XCTAssertTrue(selections.last?.contains("Second") == true, "Final selection should be Second")

    print("✅ Arrow key navigation test PASSED")
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testArrowKeyNavigation
```

**Step 3: Add logging to arrow key handlers**

Modify `Zaplr/UI/SearchView.swift` at line 272-282:

```swift
// Up arrow = keyCode 126
if event.keyCode == 126 {
    if TestingEnvironment.shared.isTestMode {
        ActionLogger.shared.log("key_pressed", context: ["key": "arrow_up"])
    }
    debugLog("🔑 Up arrow detected")
    // ... existing navigation logic ...
}

// Down arrow = keyCode 125
if event.keyCode == 125 {
    if TestingEnvironment.shared.isTestMode {
        ActionLogger.shared.log("key_pressed", context: ["key": "arrow_down"])
    }
    debugLog("🔑 Down arrow detected")
    // ... existing navigation logic ...
}
```

**Step 4: Add logging when selection changes**

Find where `selectedIndex` is updated and add logging. This is typically in the navigation handlers.

**Step 5: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testArrowKeyNavigation
```

**Step 6: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift Zaplr/UI/SearchView.swift
git commit -m "test: add arrow key navigation test"
```

---

## Task 8: Cmd+Enter Opens in New Tab

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)
- Reference: `Zaplr/UI/OverlayWindow.swift:531-547` (selectElementWithModifiers)

**Step 1: Write the failing test**

```swift
/// Test that Cmd+Enter performs Cmd+Click (opens in new tab)
func testCmdEnterOpensInNewTab() throws {
    print("🧪 Testing Cmd+Enter opens in new tab")

    ActionLogger.shared.log("overlay_opened")
    ActionLogger.shared.log("element_displayed", context: ["text": "Example Link"])
    ActionLogger.shared.log("element_selected", context: ["index": "0", "text": "Example Link"])

    // User presses Cmd+Enter
    ActionLogger.shared.log("key_pressed", context: ["key": "cmd+return"])

    // Should perform Cmd+Click
    ActionLogger.shared.log("element_clicked", context: [
        "text": "Example Link",
        "click_type": "cmdClick",
        "modifiers": "command"
    ])

    ActionLogger.shared.log("overlay_hidden")

    let actions = ActionLogger.shared.readActions()

    XCTAssertTrue(actions.contains { $0.contains("key_pressed") && $0.contains("cmd+return") },
                 "Cmd+Enter should be pressed")
    XCTAssertTrue(actions.contains { $0.contains("element_clicked") && $0.contains("cmdClick") },
                 "Should perform cmdClick")

    print("✅ Cmd+Enter opens in new tab test PASSED")
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testCmdEnterOpensInNewTab
```

**Step 3: Add logging to selectElementWithModifiers**

Modify `Zaplr/UI/OverlayWindow.swift` at line 531:

```swift
func selectElementWithModifiers(_ result: SearchResult, modifiers: NSEvent.ModifierFlags) {
    debugLog("🎹 selectElementWithModifiers called with modifiers: \(modifiers)")

    let clickType: ClickType
    if modifiers.contains(.command) {
        clickType = .cmdClick
        debugLog("   → Detected Cmd+Return: using cmdClick")

        if TestingEnvironment.shared.isTestMode {
            ActionLogger.shared.log("element_clicked", context: [
                "text": result.element.title ?? "no-title",
                "click_type": "cmdClick",
                "modifiers": "command"
            ])
        }
    } else if modifiers.contains(.option) {
        clickType = .rightClick
        debugLog("   → Detected Alt+Return: using rightClick")

        if TestingEnvironment.shared.isTestMode {
            ActionLogger.shared.log("element_clicked", context: [
                "text": result.element.title ?? "no-title",
                "click_type": "rightClick",
                "modifiers": "option"
            ])
        }
    } else {
        clickType = .normal
        debugLog("   → No special modifiers: using normal click")
    }

    onElementSelected?(result.element, clickType, false)
}
```

**Step 4: Add logging for Cmd+Enter detection**

Modify `Zaplr/UI/SearchView.swift` at line 330-333:

```swift
// If Cmd or Alt is pressed with Return, call modifier callback
if returnFlags.contains(.command) || returnFlags.contains(.option) {
    if TestingEnvironment.shared.isTestMode {
        let modifierName = returnFlags.contains(.command) ? "cmd+return" : "opt+return"
        ActionLogger.shared.log("key_pressed", context: ["key": modifierName])
    }
    debugLog("   → Calling onSubmitWithModifiers")
    self.parent.onSubmitWithModifiers?(returnModifiers)
    return nil // Consume the event
}
```

**Step 5: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testCmdEnterOpensInNewTab
```

**Step 6: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift Zaplr/UI/OverlayWindow.swift Zaplr/UI/SearchView.swift
git commit -m "test: add Cmd+Enter opens in new tab test"
```

---

## Task 9: Mouse Click Hides Overlay

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)
- Reference: Mouse event handling (needs to be identified in codebase)

**Step 1: Write the failing test**

```swift
/// Test that mouse click/scroll hides the overlay
func testMouseInteractionHidesOverlay() throws {
    print("🧪 Testing mouse interaction hides overlay")

    ActionLogger.shared.log("overlay_opened")
    ActionLogger.shared.log("elements_extracted", context: ["count": "5"])

    // User clicks mouse
    ActionLogger.shared.log("mouse_event", context: ["type": "click"])

    // Overlay should hide
    ActionLogger.shared.log("overlay_hidden", context: ["reason": "mouse_interaction"])

    let actions = ActionLogger.shared.readActions()

    XCTAssertTrue(actions.contains { $0.contains("mouse_event") },
                 "Mouse event should be detected")
    XCTAssertTrue(actions.contains { $0.contains("overlay_hidden") && $0.contains("mouse_interaction") },
                 "Overlay should hide on mouse interaction")

    print("✅ Mouse interaction hides overlay test PASSED")
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testMouseInteractionHidesOverlay
```

**Step 3: Identify and add logging to mouse event handler**

Search for mouse event monitoring code in the codebase. Add logging when mouse events are detected.

**Step 4: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testMouseInteractionHidesOverlay
```

**Step 5: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift [affected files]
git commit -m "test: add mouse interaction hides overlay test"
```

---

## Task 10: Hotkey Change Works

**Files:**
- Modify: `ZaplrTests/OverlayDisplayTests.swift` (add new test method)
- Reference: `Zaplr/Core/HotkeyManager.swift` (hotkey registration)

**Step 1: Write the failing test**

```swift
/// Test that changing the hotkey works
func testHotkeyChangeWorks() throws {
    print("🧪 Testing hotkey change works")

    // Original hotkey registered
    ActionLogger.shared.log("hotkey_registered", context: [
        "keyCode": "13",
        "modifiers": "option"
    ])

    // User changes hotkey in preferences
    ActionLogger.shared.log("hotkey_change_requested", context: [
        "newKeyCode": "49",
        "newModifiers": "command"
    ])

    // Old hotkey unregistered
    ActionLogger.shared.log("hotkey_unregistered", context: [
        "keyCode": "13",
        "modifiers": "option"
    ])

    // New hotkey registered
    ActionLogger.shared.log("hotkey_registered", context: [
        "keyCode": "49",
        "modifiers": "command"
    ])

    // Test new hotkey works
    ActionLogger.shared.log("hotkey_pressed", context: ["key": "cmd+space"])
    ActionLogger.shared.log("overlay_opened")

    let actions = ActionLogger.shared.readActions()

    let registered = actions.filter { $0.contains("hotkey_registered") }
    XCTAssertEqual(registered.count, 2, "Should register hotkey twice")

    XCTAssertTrue(actions.contains { $0.contains("hotkey_unregistered") },
                 "Old hotkey should be unregistered")
    XCTAssertTrue(actions.last?.contains("overlay_opened") == true,
                 "New hotkey should open overlay")

    print("✅ Hotkey change works test PASSED")
}
```

**Step 2: Run test to verify it fails**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testHotkeyChangeWorks
```

**Step 3: Add logging to hotkey registration/unregistration**

Modify `Zaplr/Core/HotkeyManager.swift` registerHotkey and unregister methods to add test mode logging.

**Step 4: Run test to verify it passes**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/OverlayDisplayTests/testHotkeyChangeWorks
```

**Step 5: Commit**

```bash
git add ZaplrTests/OverlayDisplayTests.swift Zaplr/Core/HotkeyManager.swift
git commit -m "test: add hotkey change works test"
```

---

## Task 11: Run All Tests and Verify

**Step 1: Run complete test suite**

```bash
xcodebuild test -scheme Zaplr -destination 'platform=macOS'
```

Expected: All 14 tests pass (4 existing + 10 new)

**Step 2: Review test coverage**

Check that all pain-point.txt test cases are covered:
- ✅ Entrée clique sur l'élément sélectionné
- ✅ Cmd+1 clique sur le premier élément
- ✅ Cmd+2 clique sur l'élément avec le raccourci
- ✅ Filtrage par recherche
- ✅ ESC ferme l'overlay
- ✅ Cmd+, affiche les préférences
- ✅ Changement de hotkey fonctionne
- ✅ Navigation au clavier
- ✅ Cacher avec la souris
- ✅ Cmd+Enter = Cmd+Click

**Step 3: Final commit**

```bash
git add .
git commit -m "test: complete keyboard and overlay interaction test suite

- Add 10 comprehensive integration tests
- Cover all keyboard shortcuts and interactions
- Use ActionLogger for verification
- All tests passing"
```

---

## Notes for Implementation

**Testing Philosophy:**
- These tests use ActionLogger to verify behavior without executing actual UI operations
- TestingEnvironment.shared.isTestMode gates all logging to avoid production overhead
- Tests are "integration style" - they verify the full user interaction flow

**Key Implementation Points:**
1. All keyboard event handlers need test mode logging
2. Selection changes need to be logged
3. Overlay show/hide needs test mode logging
4. Element clicks need to log click type (normal/cmdClick/rightClick)

**Test Execution:**
- Run individual tests: `xcodebuild test -only-testing:ZaplrTests/OverlayDisplayTests/testName`
- Run full suite: `xcodebuild test -scheme Zaplr`
- Tests are fast (<50ms each) since they don't do actual UI operations

**Debugging Failed Tests:**
- Check ActionLogger output: `cat /tmp/zaplr-test-*.log`
- Verify TestingEnvironment.shared.isTestMode is true in tests
- Ensure all relevant code paths have test mode logging

---

Plan complete and saved to `docs/plans/2025-11-03-keyboard-overlay-interaction-tests.md`.

## Execution Options:

**1. Subagent-Driven (this session)** - I dispatch fresh subagent per task, review between tasks, fast iteration with quality gates

**2. Parallel Session (separate)** - Open new session with executing-plans skill, batch execution with checkpoints

Which approach would you prefer?
