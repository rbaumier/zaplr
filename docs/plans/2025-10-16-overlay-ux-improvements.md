# Overlay UX Improvements Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Improve overlay usability with better hotkey handling, label styling, window layering, duplicate detection, and click-outside-to-close behavior.

**Architecture:** Fix 6 distinct UX issues: (1) hotkey toggle should clear input when already open, (2) labels should be inside highlights with yellow background and black text, (3) eliminate duplicate elements, (4) fix empty results bug, (5) ensure highlights render below EKLR overlay window, (6) add click-outside-to-close.

**Tech Stack:** Swift, SwiftUI, AppKit, Metal rendering, Accessibility API

---

## Task 1: Hotkey Toggle - Clear Input When Already Open

**Files:**
- Modify: `EKLR/UI/OverlayWindow.swift:75-114`
- Modify: `EKLR/EKLRApp.swift:50-52`

**Step 1: Add isVisible state tracking to OverlayWindowController**

In `EKLR/UI/OverlayWindow.swift`, add property at line 43:
```swift
@Published var isVisible: Bool = false
```

**Step 2: Update show() to detect if already visible**

In `EKLR/UI/OverlayWindow.swift`, modify `show()` function at line 75:
```swift
func show(targetApp: NSRunningApplication? = nil) {
    // If already visible, just clear the search input and return
    if isVisible {
        searchQuery = ""
        // Reset to show all elements
        updateResults()
        return
    }

    isVisible = true

    if window == nil {
        createWindow()
    }

    // ... rest of existing show() code
}
```

**Step 3: Update hide() to set isVisible = false**

In `EKLR/UI/OverlayWindow.swift`, modify `hide()` function (find it after show()):
```swift
func hide() {
    isVisible = false
    window?.orderOut(nil)
    highlightRenderer.hide()

    // ... rest of existing hide() code
}
```

**Step 4: Test the hotkey toggle behavior**

Run: `./build.sh`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F to open overlay
2. Type some text in search field
3. Press Cmd+Alt+Ctrl+Shift+F again
Expected: Search field clears, all elements shown again

**Step 5: Commit**

```bash
git add EKLR/UI/OverlayWindow.swift
git commit -m "feat: clear search input when pressing hotkey while overlay is open"
```

---

## Task 2: Label Styling - Yellow Background with Black Text Inside Highlight

**Files:**
- Modify: `EKLR/Rendering/HighlightRenderer.swift:250-282`

**Step 1: Change label positioning to inside highlight (right edge)**

In `EKLR/Rendering/HighlightRenderer.swift`, modify `createLabelLayer()` at line 250:
```swift
private func createLabelLayer(for highlight: Highlight, in metalView: MTKView) -> CATextLayer {
    guard let label = highlight.label else {
        fatalError("createLabelLayer called without label")
    }

    // Position label INSIDE highlight at right edge
    let labelSize = CGSize(width: 70, height: 30)
    let screenHeight = NSScreen.main?.frame.height ?? 0

    // Position: Inside highlight, right-aligned with 4px padding from edge
    // Vertically centered
    let labelOrigin = CGPoint(
        x: highlight.frame.maxX - labelSize.width - 4,  // 4px from right edge, INSIDE
        y: screenHeight - highlight.frame.midY - labelSize.height / 2  // Centered vertically
    )

    // Create text layer
    let textLayer = CATextLayer()
    textLayer.frame = CGRect(origin: labelOrigin, size: labelSize)
    textLayer.string = label
    textLayer.fontSize = 16
    textLayer.font = NSFont.boldSystemFont(ofSize: 16)
    textLayer.alignmentMode = .center
    // Black text on yellow background
    textLayer.foregroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)  // Black text
    textLayer.backgroundColor = CGColor(red: 1, green: 0.8, blue: 0, alpha: 0.95)  // Yellow background
    textLayer.cornerRadius = 6
    textLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0

    return textLayer
}
```

**Step 2: Build and test label appearance**

Run: `./build.sh`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F
2. Observe labels on highlighted elements
Expected: Yellow badges with black text, positioned at right edge INSIDE each highlight box

**Step 3: Commit**

```bash
git add EKLR/Rendering/HighlightRenderer.swift
git commit -m "feat: style labels with yellow background and black text inside highlights"
```

---

## Task 3: Fix Duplicate Elements - Investigate and Fix

**Files:**
- Review: `EKLR/Core/AccessibilityExtractor.swift:155-172` (deduplication logic)
- Add debug logging to diagnose

**Step 1: Add diagnostic logging to deduplication**

In `EKLR/Core/AccessibilityExtractor.swift`, modify `deduplicateElements()` at line 155:
```swift
private func deduplicateElements(_ elements: [UIElement]) -> [UIElement] {
    // Remove duplicates where multiple AX elements have the same title AND frame
    var seen = Set<String>()
    var uniqueElements: [UIElement] = []
    var duplicateCount = 0

    for element in elements {
        // Create unique key from title and frame
        let key = "\(element.title)|\(element.frame.origin.x)|\(element.frame.origin.y)|\(element.frame.width)|\(element.frame.height)"

        if !seen.contains(key) {
            seen.insert(key)
            uniqueElements.append(element)
        } else {
            duplicateCount += 1
            debugLog("🔄 Duplicate found: '\(element.title)' at \(element.frame)")
        }
    }

    if duplicateCount > 0 {
        debugLog("📊 Deduplication: \(elements.count) -> \(uniqueElements.count) (removed \(duplicateCount) duplicates)")
    }

    return uniqueElements
}
```

**Step 2: Build and test with logging**

Run: `./build.sh`
Run: `echo "" > /tmp/eklr-debug.log`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F
2. Check log for duplicate detection
Run: `tail -50 /tmp/eklr-debug.log | grep -E "(Duplicate|Deduplication)"`

**Step 3: Review duplicates pattern**

If duplicates still appear:
- Check if frame values are identical (floating point precision)
- Consider adding title normalization (trim whitespace)
- Check if role should be part of unique key

**Step 4: If needed, enhance deduplication with role**

If same title at same position but different roles (e.g., button vs link), update key:
```swift
let key = "\(element.title)|\(element.role)|\(element.frame.origin.x)|\(element.frame.origin.y)|\(element.frame.width)|\(element.frame.height)"
```

**Step 5: Commit**

```bash
git add EKLR/Core/AccessibilityExtractor.swift
git commit -m "fix: add diagnostic logging for duplicate element detection"
```

---

## Task 4: Fix Empty Results Bug - Investigate No Elements Found

**Files:**
- Review: `EKLR/Core/AccessibilityExtractor.swift:35-149` (extraction logic)
- Add diagnostic logging

**Step 1: Add logging to track extraction flow**

In `EKLR/Core/AccessibilityExtractor.swift`, add logging at key points:

After line 117 (after extraction completes), enhance existing log:
```swift
let rawElements = await extractElementsRecursive(from: sourceElement, timeout: timeout)

debugLog("🔍 Raw extraction: \(rawElements.count) elements from \(focusedApp.bundleIdentifier ?? "unknown")")
if rawElements.isEmpty {
    debugLog("⚠️ No elements extracted - possible causes:")
    debugLog("   - App has no accessibility elements")
    debugLog("   - Timeout too short (\(timeout)s)")
    debugLog("   - Focused window not found")
    debugLog("   - WebArea extraction failed")
}
```

**Step 2: Add logging to recursive extraction**

In `EKLR/Core/AccessibilityExtractor.swift`, at line 174 in `extractElementsRecursive()`, add after role check:
```swift
guard let role = getAttribute(element: element, attribute: kAXRoleAttribute) as? String else {
    return []
}

// Log every element type we encounter (first 50 only to avoid spam)
if elements.count < 50 {
    debugLog("🔎 Checking element: role=\(role)")
}
```

**Step 3: Add logging for WebArea extraction path**

Already has logging at lines 161-200, verify it's active.

**Step 4: Test with logging enabled**

Run: `./build.sh`
Run: `echo "" > /tmp/eklr-debug.log`
Manual test:
1. Open app that sometimes shows no results
2. Press Cmd+Alt+Ctrl+Shift+F
3. Check logs
Run: `tail -100 /tmp/eklr-debug.log`

**Step 5: Identify root cause and fix**

Common causes:
- Timeout too short: Increase timeout in `show()` call
- WebArea not detected: Verify WebArea extraction logic
- Cache stale: Check cache invalidation
- Focused window wrong: Verify targetApp capture

**Step 6: Commit diagnostic improvements**

```bash
git add EKLR/Core/AccessibilityExtractor.swift
git commit -m "debug: add comprehensive logging for empty results investigation"
```

---

## Task 5: Window Layering - Highlights Below EKLR Overlay

**Files:**
- Modify: `EKLR/Rendering/HighlightRenderer.swift:169-198` (window setup)
- Modify: `EKLR/UI/OverlayWindow.swift:5-33` (overlay window level)

**Step 1: Document current window levels**

Check current levels:
- OverlayWindow (line 15): `.floating` = level 3
- HighlightRenderer window (line 182): `CGWindowLevelForKey(.floatingWindow) + 1` = level 4

Problem: Highlights (level 4) are ABOVE overlay (level 3), should be reversed.

**Step 2: Lower highlight window level to below overlay**

In `EKLR/Rendering/HighlightRenderer.swift`, modify line 182:
```swift
// Set to .floating - 1 to appear BELOW overlay window
// Overlay is at .floating (level 3), highlights at level 2
window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) - 1)
```

**Step 3: Verify overlay window level is correct**

In `EKLR/UI/OverlayWindow.swift`, confirm line 15 is:
```swift
self.level = .floating  // Level 3 - above highlights
```

**Step 4: Test window layering**

Run: `./build.sh`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F to show overlay
2. Type to filter results
3. Verify highlights appear BEHIND the overlay search box
Expected: Can see overlay UI clearly, highlights behind it

**Step 5: Add debug logging for window levels**

In `EKLR/Rendering/HighlightRenderer.swift`, after line 197:
```swift
print("✅ HighlightRenderer window created at level \(window.level.rawValue)")
debugLog("🪟 Highlight window level: \(window.level.rawValue)")
```

In `EKLR/UI/OverlayWindow.swift`, after line 22:
```swift
debugLog("🪟 Overlay window level: \(self.level.rawValue)")
```

**Step 6: Commit**

```bash
git add EKLR/Rendering/HighlightRenderer.swift EKLR/UI/OverlayWindow.swift
git commit -m "fix: place highlight markers below overlay window for correct layering"
```

---

## Task 6: Click Outside to Close - Implement Global Click Monitor

**Files:**
- Modify: `EKLR/UI/OverlayWindow.swift:170-189` (click monitor)

**Step 1: Review existing click monitor implementation**

Check lines 170-189 in `EKLR/UI/OverlayWindow.swift`.
Current implementation exists but may not be working correctly.

**Step 2: Fix click monitor to properly detect outside clicks**

In `EKLR/UI/OverlayWindow.swift`, verify and fix `installClickOutsideMonitor()`:
```swift
private func installClickOutsideMonitor() {
    // Remove existing monitor if any
    if let monitor = clickOutsideMonitor {
        NSEvent.removeMonitor(monitor)
    }

    // Monitor for mouse clicks outside the overlay window
    clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
        guard let self = self, let window = self.window else { return }

        // Get click location in screen coordinates
        let clickLocation = NSEvent.mouseLocation

        // Convert to window coordinates
        let windowFrame = window.frame

        // Check if click is outside window bounds
        if !windowFrame.contains(clickLocation) {
            debugLog("👆 Click outside overlay detected, closing")
            self.hide()
        }
    }
}
```

**Step 3: Ensure monitor is removed when hiding**

In `EKLR/UI/OverlayWindow.swift`, update `hide()` function to remove monitor:
```swift
func hide() {
    isVisible = false
    window?.orderOut(nil)
    highlightRenderer.hide()

    // Remove click monitor
    if let monitor = clickOutsideMonitor {
        NSEvent.removeMonitor(monitor)
        clickOutsideMonitor = nil
    }

    // Clear search and results
    searchQuery = ""
    results = []
    allElements = []
}
```

**Step 4: Test click-outside behavior**

Run: `./build.sh`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F to open overlay
2. Click anywhere outside the overlay window
Expected: Overlay closes immediately

**Step 5: Test that clicks inside overlay don't close it**

Manual test:
1. Open overlay
2. Click on search field
3. Click on a result
Expected: Overlay stays open (until result is selected)

**Step 6: Commit**

```bash
git add EKLR/UI/OverlayWindow.swift
git commit -m "fix: close overlay when clicking outside the window"
```

---

## Final Testing Checklist

**Test 1: Hotkey toggle clears input**
- [ ] Open overlay, type text, press hotkey again → input clears

**Test 2: Labels styled correctly**
- [ ] Labels have yellow background
- [ ] Labels have black text
- [ ] Labels positioned inside highlight at right edge

**Test 3: No duplicates**
- [ ] Same element doesn't get multiple keyboard shortcuts
- [ ] Check logs for deduplication stats

**Test 4: Results always appear**
- [ ] Test with multiple apps (browser, Finder, etc.)
- [ ] Check logs if empty results occur

**Test 5: Window layering correct**
- [ ] Highlights render behind overlay window
- [ ] Can see overlay UI clearly

**Test 6: Click outside closes**
- [ ] Click outside overlay → closes
- [ ] Click inside overlay → stays open

---

## Commit Final Integration

```bash
git add -A
git commit -m "feat: complete overlay UX improvements

- Clear input when toggling overlay with hotkey
- Style labels with yellow background and black text inside highlights
- Improve duplicate detection with diagnostic logging
- Add comprehensive logging for empty results debugging
- Fix window layering so highlights appear below overlay
- Implement click-outside-to-close behavior"
```
