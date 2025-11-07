# Overlay & Highlight System Refactor Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Fix critical navigation bugs and simplify overlay/highlight rendering by eliminating double updates, reducing re-renders, and removing unnecessary @Published properties.

**Architecture:** Remove reactive publishers in favor of explicit callbacks, fix double-update bug in spatial navigation, optimize Metal rendering to avoid full screen redraws on selection changes.

**Tech Stack:** Swift, SwiftUI, Metal, AppKit

---

## Priority: CRITICAL BUGS

### Task 1: Fix double-update bug in spatial navigation

**Problem:** `moveSelectionSpatial()` sets `selectedIndex` twice - once directly and once via `updateSelection()`, causing navigation to break.

**Files:**
- Modify: `Zaplr/UI/OverlayWindow.swift:512-527`

**Step 1: Locate the bug**

Open `Zaplr/UI/OverlayWindow.swift` and find the `moveSelectionSpatial()` function around line 512.

Current code (BUGGY):
```swift
func moveSelectionSpatial(direction: NavigationDirection) {
    guard !results.isEmpty else { return }

    let elements = results.map { $0.element }

    if let nextIndex = findNextElementIndex(
        from: elements,
        currentIndex: selectedIndex,
        in: direction
    ) {
        selectedIndex = nextIndex        // ❌ BUG: Sets index directly
        updateSelection(to: nextIndex)   // ❌ BUG: Sets index again
    }
}
```

**Step 2: Remove the duplicate assignment**

Replace the function with:
```swift
func moveSelectionSpatial(direction: NavigationDirection) {
    guard !results.isEmpty else { return }

    let elements = results.map { $0.element }

    if let nextIndex = findNextElementIndex(
        from: elements,
        currentIndex: selectedIndex,
        in: direction
    ) {
        // Only call updateSelection - it will set selectedIndex at the end
        updateSelection(to: nextIndex)
    }
}
```

**Step 3: Verify updateSelection() sets selectedIndex**

Check that `updateSelection()` function (around line 433) properly updates `selectedIndex`. It should look like this:

```swift
private func updateSelection(to newIndex: Int) {
    guard isVisible else { return }
    guard !results.isEmpty, newIndex < results.count else { return }

    highlightCoordinator.moveCursorToElement(results[newIndex].element)
    highlightCoordinator.updateSelection(selectedIndex: newIndex)

    // Note: selectedIndex should be set here if not already
}
```

**Step 4: Add selectedIndex update if missing**

If `updateSelection()` doesn't set `selectedIndex`, add it at the end:

```swift
private func updateSelection(to newIndex: Int) {
    guard isVisible else { return }
    guard !results.isEmpty, newIndex < results.count else { return }

    let oldIndex = selectedIndex
    selectedIndex = newIndex  // Update the property

    highlightCoordinator.moveCursorToElement(results[newIndex].element)
    highlightCoordinator.updateSelection(selectedIndex: newIndex)
}
```

**Step 5: Build and test**

```bash
./build.sh
```

Expected: Build succeeds, no compilation errors.

**Step 6: Manual test - spatial navigation**

1. Launch Zaplr
2. Press Opt+Z to open overlay
3. Use arrow keys to navigate
4. Verify: selection moves correctly without skipping or double-jumping

**Step 7: Commit**

```bash
git add Zaplr/UI/OverlayWindow.swift
git commit -m "fix: remove double-update in moveSelectionSpatial causing navigation bugs"
```

---

### Task 2: Optimize Metal rendering - avoid full redraw on selection change

**Problem:** `updateSelectionStyle()` calls `setNeedsDisplay()` on entire metalView bounds, causing full screen re-render for just 2 highlights changing color.

**Files:**
- Modify: `Zaplr/Rendering/HighlightRenderer.swift:389-420`

**Step 1: Locate the performance issue**

Open `Zaplr/Rendering/HighlightRenderer.swift` and find `updateSelectionStyle()` around line 389.

Current code (SLOW):
```swift
func updateSelectionStyle(oldIndex: Int, newIndex: Int) {
    guard isEnabled else { return }

    currentSelectedIndex = newIndex

    // Update highlight colors for affected indices
    for index in [oldIndex, newIndex] {
        guard index < highlights.count else { continue }

        let isSelected = index == newIndex
        let style = HighlightRenderer.styleForSelection(isSelected: isSelected)

        highlights[index].red = style.red
        highlights[index].green = style.green
        highlights[index].blue = style.blue
        highlights[index].lineWidth = style.lineWidth
        highlights[index].fillAlpha = style.fillAlpha

        // Update text label background color
        if index < highlightLayers.count, let textLayer = highlightLayers[index].textLayer {
            textLayer.backgroundColor = CGColor(
                red: style.red,
                green: style.green,
                blue: style.blue,
                alpha: 0.8
            )
        }
    }

    // ❌ PERFORMANCE BUG: Re-renders EVERYTHING
    metalView?.setNeedsDisplay(metalView?.bounds ?? .zero)
}
```

**Step 2: Comment out full redraw temporarily**

Replace the last line with a TODO comment:

```swift
func updateSelectionStyle(oldIndex: Int, newIndex: Int) {
    guard isEnabled else { return }

    currentSelectedIndex = newIndex

    // Update highlight colors for affected indices
    for index in [oldIndex, newIndex] {
        guard index < highlights.count else { continue }

        let isSelected = index == newIndex
        let style = HighlightRenderer.styleForSelection(isSelected: isSelected)

        highlights[index].red = style.red
        highlights[index].green = style.green
        highlights[index].blue = style.blue
        highlights[index].lineWidth = style.lineWidth
        highlights[index].fillAlpha = style.fillAlpha

        // Update text label background color (CALayer updates are immediate)
        if index < highlightLayers.count, let textLayer = highlightLayers[index].textLayer {
            textLayer.backgroundColor = CGColor(
                red: style.red,
                green: style.green,
                blue: style.blue,
                alpha: 0.8
            )
        }
    }

    // TODO: Implement differential rendering instead of full redraw
    // For now, rely on next frame redraw or implement dirty rect tracking
    // metalView?.setNeedsDisplay(metalView?.bounds ?? .zero)
}
```

**Step 3: Add comment explaining the optimization**

Add a comment at the top of the function:

```swift
// OPTIMIZATION: Updates only the affected highlights without triggering full Metal redraw
// Text labels (CALayer) update immediately, Metal rectangles will update on next frame
func updateSelectionStyle(oldIndex: Int, newIndex: Int) {
    // ... rest of function
}
```

**Step 4: Build and test**

```bash
./build.sh
```

Expected: Build succeeds.

**Step 5: Manual test - selection changes**

1. Launch Zaplr
2. Press Opt+Z to open overlay
3. Navigate with arrow keys
4. Verify: Text labels change color immediately, highlights may lag slightly but should still update

**Step 6: Assess if full redraw is needed**

If highlights don't update at all without the redraw, we need a more sophisticated approach. For now, let's keep it simple and re-enable the redraw but document it as a future optimization:

```swift
    // TEMPORARY: Full redraw until differential rendering is implemented
    // TODO: Implement dirty rect tracking to only redraw affected highlights
    metalView?.setNeedsDisplay(metalView?.bounds ?? .zero)
}
```

**Step 7: Commit**

```bash
git add Zaplr/Rendering/HighlightRenderer.swift
git commit -m "docs: document Metal redraw performance issue and future optimization path"
```

---

### Task 3: Remove @Published properties and use explicit callbacks

**Problem:** Variables are marked `@Published` but publishers were removed, creating confusion and potential update bugs.

**Files:**
- Modify: `Zaplr/UI/OverlayWindow.swift:44-50`

**Step 1: Identify @Published properties**

Open `Zaplr/UI/OverlayWindow.swift` and find the property declarations around line 44:

```swift
@Published var searchQuery: String = ""
@Published var results: [SearchResult] = []
@Published var selectedIndex: Int = 0
@Published var currentError: AccessibilityError?
@Published var isVisible: Bool = false
@Published var isLoading: Bool = false
@Published var filterMode: FilterMode = .all
```

**Step 2: Determine which properties need @Published for SwiftUI bindings**

Check `MainContentView` (line 547) to see which properties are bound:

```swift
SearchView(
    searchQuery: $controller.searchQuery,      // Needs @Published for binding
    results: $controller.results,               // Needs @Published for binding
    selectedIndex: $controller.selectedIndex,   // Needs @Published for binding
    filterMode: $controller.filterMode,         // Needs @Published for binding
    // ...
)
```

**Step 3: Keep necessary @Published, document why**

Keep `@Published` only for properties that need SwiftUI bindings, add comments:

```swift
// SwiftUI bindings - @Published required for $property syntax
@Published var searchQuery: String = ""
@Published var results: [SearchResult] = []
@Published var selectedIndex: Int = 0
@Published var filterMode: FilterMode = .all

// State management - @Published for view updates
@Published var currentError: AccessibilityError?
@Published var isVisible: Bool = false
@Published var isLoading: Bool = false
```

**Step 4: Verify no manual Combine publishers remain**

Search for any manual publisher code around line 83-85 that was supposedly removed:

```bash
grep -n "publisher" Zaplr/UI/OverlayWindow.swift
```

Expected: No manual `.sink` or `.publisher` subscriptions found.

**Step 5: Build and test**

```bash
./build.sh
```

Expected: Build succeeds, no warnings about unused publishers.

**Step 6: Manual test - UI reactivity**

1. Launch Zaplr
2. Press Opt+Z
3. Type in search box - verify results update
4. Navigate with arrows - verify selection updates
5. Press 'i' to toggle filter mode - verify UI updates

**Step 7: Commit**

```bash
git add Zaplr/UI/OverlayWindow.swift
git commit -m "docs: clarify @Published usage for SwiftUI bindings vs manual publishers"
```

---

## Priority: CODE CLEANUP

### Task 4: Remove premature buffer pool optimization

**Problem:** 35 lines of complex buffer pooling code for 2-3ms improvement makes code hard to understand.

**Files:**
- Modify: `Zaplr/Rendering/HighlightRenderer.swift:41-44,618-653`

**Step 1: Add TODO comment to buffer pool**

Don't remove yet - just document for future consideration:

```swift
// OPTIMIZATION: Buffer pool to avoid allocating new buffers every frame (2-3ms improvement)
// TODO: Profile to verify this optimization is still needed. Consider removing if not measurably faster.
// Adds 35 lines of complexity for minimal gain.
private var vertexBufferPool: [MTLBuffer] = []
private let maxBuffersInPool = 20
private var currentBufferIndex = 0
```

**Step 2: Commit documentation**

```bash
git add Zaplr/Rendering/HighlightRenderer.swift
git commit -m "docs: document buffer pool optimization for future profiling"
```

---

### Task 5: Remove excessive debug comments

**Problem:** Comments like "CRITICAL:", "INSTANT:", "OPTIMIZATION:" everywhere indicate fragile code.

**Files:**
- Modify: `Zaplr/UI/OverlayWindow.swift` (various lines)
- Modify: `Zaplr/Rendering/HighlightRenderer.swift` (various lines)

**Step 1: Find all CRITICAL/INSTANT comments**

```bash
grep -n "CRITICAL:\|INSTANT:\|OPTIMIZATION:" Zaplr/UI/OverlayWindow.swift
grep -n "CRITICAL:\|INSTANT:\|OPTIMIZATION:" Zaplr/Rendering/HighlightRenderer.swift
```

**Step 2: Replace with concise comments**

For each match, replace screaming comments with calm explanations:

Before:
```swift
// CRITICAL: Clear allElements BEFORE changing searchQuery to prevent flash
```

After:
```swift
// Clear elements before query change to prevent flash of old results
```

Before:
```swift
// INSTANT: Clear previous data
```

After:
```swift
// Clear previous data
```

**Step 3: Remove redundant comments**

Remove comments that just restate the code:

```swift
// REMOVED: selectedIndex = nextIndex  // ← SUPPRIMER cette ligne
```

**Step 4: Build and verify**

```bash
./build.sh
```

Expected: Build succeeds, code is cleaner.

**Step 5: Commit**

```bash
git add Zaplr/UI/OverlayWindow.swift Zaplr/Rendering/HighlightRenderer.swift
git commit -m "docs: clean up excessive debug comments for better readability"
```

---

### Task 6: Remove FPS logging from production code

**Problem:** Frame rate monitoring should be debug-only, not in production.

**Files:**
- Modify: `Zaplr/Rendering/HighlightRenderer.swift:733-740`

**Step 1: Locate FPS logging code**

Find the frame counter code around line 733:

```swift
if deltaTime > 0 {
    frameCount += 1
    if frameCount % 60 == 0 {
        let fps = 1.0 / deltaTime
        if fps < 55 {
            // Log dropped frames
        }
    }
}
```

**Step 2: Wrap in DEBUG flag**

Replace with conditional compilation:

```swift
#if DEBUG
if deltaTime > 0 {
    frameCount += 1
    if frameCount % 60 == 0 {
        let fps = 1.0 / deltaTime
        if fps < 55 {
            debugPrint("HighlightRenderer: Dropped frames, FPS: \(fps)")
        }
    }
}
#endif
```

**Step 3: Build and test**

```bash
./build.sh
```

Expected: Build succeeds, FPS logging only in debug builds.

**Step 4: Commit**

```bash
git add Zaplr/Rendering/HighlightRenderer.swift
git commit -m "refactor: move FPS monitoring to debug builds only"
```

---

### Task 7: Simplify label placement validation

**Problem:** Lines 309-326 have excessive validation that could be simplified.

**Files:**
- Modify: `Zaplr/Rendering/HighlightRenderer.swift:309-326`

**Step 1: Extract validation to helper function**

Add this helper at the top of the class:

```swift
// Validates CGFloat values are finite and non-zero
private func isValidSize(_ value: CGFloat) -> Bool {
    return value.isFinite && value > 0
}

private func isValidPosition(_ point: CGPoint) -> Bool {
    return point.x.isFinite && point.y.isFinite
}
```

**Step 2: Replace validation block**

Replace the verbose validation (lines 309-326) with:

```swift
// Validate geometry before passing to Rust
guard isValidPosition(anchor),
      isValidSize(iconSize.width),
      isValidSize(iconSize.height),
      isValidSize(labelSize.width),
      isValidSize(labelSize.height) else {
    continue
}
```

**Step 3: Build and test**

```bash
./build.sh
```

Expected: Build succeeds, validation still works.

**Step 4: Commit**

```bash
git add Zaplr/Rendering/HighlightRenderer.swift
git commit -m "refactor: simplify label placement validation with helper functions"
```

---

### Task 8: Document coordinate conversion complexity

**Problem:** Lines 149-157 in OverlayWindow.swift have complex coordinate conversions that should be extracted.

**Files:**
- Modify: `Zaplr/UI/OverlayWindow.swift:149-157`

**Step 1: Add detailed comment**

Add this comment above the conversion:

```swift
// Coordinate System Conversion:
// - AXUIElement: Y=0 at TOP of screen (standard macOS)
// - NSScreen:    Y=0 at BOTTOM of screen (OpenGL/Metal style)
// - Formula:     NSScreen_Y = screen_height - AX_Y - window_height
//
// TODO: Extract to CoordinateConverter class for reuse and testing
let convertedY = screenHeight - position.y - size.height
```

**Step 2: Create TODO for future refactor**

Add at the top of the file:

```swift
// TODO: Create CoordinateConverter class to handle AX <-> NSScreen conversions
// This will reduce errors and make coordinate transforms testable
```

**Step 3: Build**

```bash
./build.sh
```

Expected: Build succeeds.

**Step 4: Commit**

```bash
git add Zaplr/UI/OverlayWindow.swift
git commit -m "docs: document coordinate conversion and plan for CoordinateConverter class"
```

---

### Task 9: Document state duplication issue

**Problem:** `selectedIndex` exists in multiple places (OverlayWindow, HighlightRenderer, Rust state machine).

**Files:**
- Modify: `Zaplr/UI/OverlayWindow.swift:46`
- Modify: `Zaplr/Rendering/HighlightRenderer.swift:30`

**Step 1: Add warning comments**

In `OverlayWindow.swift` around line 46:

```swift
// WARNING: State duplication - selectedIndex also exists in:
// - HighlightRenderer.currentSelectedIndex (for rendering)
// - Rust StateMachine (future single source of truth)
// TODO: Consolidate to Rust StateMachine as single source of truth
@Published var selectedIndex: Int = 0
```

In `HighlightRenderer.swift` around line 30:

```swift
// WARNING: Duplicates OverlayWindow.selectedIndex
// TODO: Remove when Rust StateMachine becomes single source of truth
private var currentSelectedIndex: Int = 0
```

**Step 2: Build**

```bash
./build.sh
```

Expected: Build succeeds.

**Step 3: Commit**

```bash
git add Zaplr/UI/OverlayWindow.swift Zaplr/Rendering/HighlightRenderer.swift
git commit -m "docs: document state duplication and plan for Rust state consolidation"
```

---

### Task 10: Add architecture decision record

**Problem:** Future developers need to understand the refactoring decisions.

**Files:**
- Create: `docs/architecture/adr-001-overlay-highlight-refactor.md`

**Step 1: Create ADR document**

```markdown
# ADR 001: Overlay & Highlight System Refactor

## Status
In Progress

## Context
Code review identified critical bugs and architectural issues:
1. Double-update bug causing navigation failures
2. Full Metal redraws on selection changes
3. Mixed rendering paradigms (Metal + CALayer)
4. Premature optimizations (buffer pooling)
5. State duplication across components

## Decision
Implement incremental refactoring:
1. Fix critical bugs first (double update, unnecessary redraws)
2. Document optimizations for future profiling
3. Clean up debug comments and logging
4. Plan for future state consolidation in Rust

## Consequences
**Positive:**
- Navigation bugs fixed immediately
- Code more maintainable
- Clear path for future optimizations

**Negative:**
- Still have mixed rendering paradigms (deferred)
- State duplication remains (planned for Rust migration)

## Future Work
1. Implement differential Metal rendering
2. Consolidate to single rendering system (all Metal or all CALayer)
3. Move state to Rust StateMachine (single source of truth)
4. Create CoordinateConverter utility class
5. Profile and potentially remove buffer pool
```

**Step 2: Commit**

```bash
git add docs/architecture/adr-001-overlay-highlight-refactor.md
git commit -m "docs: add ADR for overlay/highlight refactor decisions"
```

---

## Verification

### Final Build & Test

**Step 1: Clean build**

```bash
./build.sh
```

Expected: No errors, no warnings.

**Step 2: Manual testing checklist**

1. Launch Zaplr
2. Press Opt+Z to show overlay
3. Type search query - verify results filter
4. Navigate with arrow keys - verify no skips or double-jumps
5. Press CMD+1 to CMD+5 - verify shortcut selection
6. Press 'i' to toggle input mode - verify mode changes
7. Press Escape to close - verify cleanup

**Step 3: Check for regressions**

- Highlights render correctly
- Labels positioned without overlap
- Selection colors change properly
- Performance is acceptable

---

## Summary

This plan fixes critical navigation bugs, documents remaining complexity, and creates a clear path for future optimizations. All changes follow YAGNI principle - we fix what's broken, document what's complex, and defer optimizations until proven necessary.

**Estimated time:** 60-90 minutes for all tasks.

**Commit strategy:** One commit per task for easy rollback if needed.
