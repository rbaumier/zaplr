# Spatial Arrow Navigation Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Replace linear list navigation with spatial 2D navigation based on element positions on screen

**Architecture:** Add a pure function that calculates the best next element based on geometric position using a weighted cone search algorithm. Replace Up/Down arrow handlers with Left/Right/Up/Down handlers that call this new spatial navigation function.

**Tech Stack:** Swift, CoreGraphics (CGRect), existing UIElement structure

---

### Task 1: Create Spatial Navigation Algorithm

**Files:**
- Create: `ZAPLR/Core/SpatialNavigation.swift`

**Step 1: Create the file with enum and function signature**

Create `ZAPLR/Core/SpatialNavigation.swift`:

```swift
import Foundation
import CoreGraphics

/// Direction for spatial navigation
enum NavigationDirection {
    case up, down, left, right
}

/// Finds the next element index using spatial 2D navigation
///
/// - Parameters:
///   - elements: All UI elements with their frames
///   - currentIndex: Currently selected element index (nil if none selected)
///   - direction: Direction to navigate
/// - Returns: Index of best candidate, or nil if none found
func findNextElementIndex(
    from elements: [UIElement],
    currentIndex: Int?,
    in direction: NavigationDirection
) -> Int? {
    // TODO: Implement in next steps
    return nil
}
```

**Step 2: Implement initial selection logic (no current selection)**

Add to `findNextElementIndex` before the return statement:

```swift
    // Handle case when nothing is selected yet
    guard let currentIndex = currentIndex, currentIndex >= 0 && currentIndex < elements.count else {
        // Select starting element based on direction
        if elements.isEmpty { return nil }

        switch direction {
        case .down, .right:
            // Find top-left element (smallest Y, then smallest X)
            let topLeft = elements.enumerated().min { a, b in
                if abs(a.element.frame.origin.y - b.element.frame.origin.y) < 1.0 {
                    return a.element.frame.origin.x < b.element.frame.origin.x
                }
                return a.element.frame.origin.y < b.element.frame.origin.y
            }
            return topLeft?.offset

        case .up, .left:
            // Find bottom-right element (largest Y, then largest X)
            let bottomRight = elements.enumerated().max { a, b in
                if abs(a.element.frame.origin.y - b.element.frame.origin.y) < 1.0 {
                    return a.element.frame.origin.x < b.element.frame.origin.x
                }
                return a.element.frame.origin.y < b.element.frame.origin.y
            }
            return bottomRight?.offset
        }
    }

    let currentElement = elements[currentIndex]
```

**Step 3: Implement directional filtering (cone search)**

Add after `let currentElement = elements[currentIndex]`:

```swift
    // Filter candidates by direction
    let candidates = elements.enumerated().filter { index, element in
        guard index != currentIndex else { return false }

        switch direction {
        case .down:
            return element.frame.midY > currentElement.frame.midY
        case .up:
            return element.frame.midY < currentElement.frame.midY
        case .right:
            return element.frame.midX > currentElement.frame.midX
        case .left:
            return element.frame.midX < currentElement.frame.midX
        }
    }

    guard !candidates.isEmpty else { return nil }
```

**Step 4: Implement weighted scoring**

Add after `guard !candidates.isEmpty else { return nil }`:

```swift
    // Calculate scores for all candidates
    let scored = candidates.map { index, element -> (index: Int, score: CGFloat) in
        let primaryAxisDistance: CGFloat
        let secondaryAxisDistance: CGFloat

        switch direction {
        case .down, .up:
            primaryAxisDistance = abs(currentElement.frame.midY - element.frame.midY)
            secondaryAxisDistance = abs(currentElement.frame.midX - element.frame.midX)
        case .left, .right:
            primaryAxisDistance = abs(currentElement.frame.midX - element.frame.midX)
            secondaryAxisDistance = abs(currentElement.frame.midY - element.frame.midY)
        }

        // Weighted score: alignment (2.5x) is more important than distance
        let score = (primaryAxisDistance * 1.0) + (secondaryAxisDistance * 2.5)

        return (index: index, score: score)
    }

    // Return candidate with lowest score
    let best = scored.min { $0.score < $1.score }
    return best?.index
```

**Step 5: Test the algorithm**

Run the app with Cmd+Alt+Ctrl+Shift+F and verify:
- File compiles without errors
- No runtime crashes when overlay opens

Expected: App builds successfully, no navigation changes yet (we haven't wired it up)

**Step 6: Commit**

```bash
git add ZAPLR/Core/SpatialNavigation.swift
git commit -m "feat: add spatial navigation algorithm with weighted cone search"
```

---

### Task 2: Wire Up Left/Right Arrow Keys

**Files:**
- Modify: `ZAPLR/ZAPLRApp.swift:251-258` (arrow key handlers)
- Modify: `ZAPLR/UI/OverlayWindow.swift:658-664` (moveSelection function)

**Step 1: Import SpatialNavigation and add Left/Right handlers**

In `ZAPLR/ZAPLRApp.swift`, locate the arrow key handling section (around line 251):

```swift
// Arrow keys - normal navigation
if event.keyCode == 125 { // Down arrow key
    overlayController.moveSelection(by: 1)  // Move down in list
    return nil
} else if event.keyCode == 126 { // Up arrow key
    overlayController.moveSelection(by: -1)  // Move up in list
    return nil
}
```

Replace it with:

```swift
// Arrow keys - spatial navigation
if event.keyCode == 125 { // Down arrow
    overlayController.moveSelectionSpatial(direction: .down)
    return nil
} else if event.keyCode == 126 { // Up arrow
    overlayController.moveSelectionSpatial(direction: .up)
    return nil
} else if event.keyCode == 123 { // Left arrow
    overlayController.moveSelectionSpatial(direction: .left)
    return nil
} else if event.keyCode == 124 { // Right arrow
    overlayController.moveSelectionSpatial(direction: .right)
    return nil
}
```

**Step 2: Add new moveSelectionSpatial method**

In `ZAPLR/UI/OverlayWindow.swift`, replace the existing `moveSelection(by:)` function (line 658):

```swift
func moveSelection(by offset: Int) {
    guard !results.isEmpty else { return }
    selectedIndex = (selectedIndex + offset + results.count) % results.count
    updateHighlights()
    moveCursorToElement(results[selectedIndex].element)
}
```

With this new implementation:

```swift
/// Spatial navigation using 2D position
func moveSelectionSpatial(direction: NavigationDirection) {
    guard !results.isEmpty else { return }

    // Extract just the elements from results
    let elements = results.map { $0.element }

    // Find next index using spatial algorithm
    if let nextIndex = findNextElementIndex(
        from: elements,
        currentIndex: selectedIndex,
        in: direction
    ) {
        selectedIndex = nextIndex
        updateHighlights()
        moveCursorToElement(results[selectedIndex].element)

        debugLog("🎯 Spatial nav \(direction): moved to index \(nextIndex)")
    } else {
        debugLog("⚠️ Spatial nav \(direction): no candidate found, staying at \(selectedIndex)")
    }
}

/// Legacy linear navigation (kept for reference, can be removed later)
func moveSelection(by offset: Int) {
    guard !results.isEmpty else { return }
    selectedIndex = (selectedIndex + offset + results.count) % results.count
    updateHighlights()
    moveCursorToElement(results[selectedIndex].element)
}
```

**Step 3: Build and test navigation**

Run: `./build.sh`

Expected: Build succeeds

**Step 4: Manual testing**

1. Open overlay with Cmd+Alt+Ctrl+Shift+F on Finder
2. Press Down arrow → should select element below
3. Press Right arrow → should select element to the right
4. Press Up arrow → should select element above
5. Press Left arrow → should select element to the left

Expected behavior:
- Navigation feels "spatial" (moves in the direction you pressed)
- Prefers elements that are aligned (same column for up/down, same row for left/right)
- Pressing arrow when no more elements in that direction keeps current selection

**Step 5: Check debug logs**

Run: `tail -f /tmp/zaplr-debug.log | grep "Spatial nav"`

Expected: See log messages like "🎯 Spatial nav down: moved to index 3"

**Step 6: Commit**

```bash
git add ZAPLR/ZAPLRApp.swift ZAPLR/UI/OverlayWindow.swift
git commit -m "feat: wire up spatial navigation for all arrow keys"
```

---

### Task 3: Test Edge Cases and Refine

**Files:**
- Modify: `ZAPLR/Core/SpatialNavigation.swift` (if bugs found)

**Step 1: Test no initial selection**

1. Open overlay
2. Press Down arrow (nothing selected yet)

Expected: Selects top-left element

**Step 2: Test boundary navigation**

1. Select bottom-most element
2. Press Down arrow

Expected: Selection doesn't change (log shows "no candidate found")

**Step 3: Test with filtered results**

1. Open overlay
2. Type "fil" to filter
3. Use arrows to navigate filtered results

Expected: Navigation works correctly with filtered subset

**Step 4: Test alignment preference**

1. Find a vertical column of elements (e.g. Finder sidebar)
2. Navigate up/down

Expected: Stays in the column, doesn't jump to other elements

**Step 5: Fix any issues discovered**

If navigation feels wrong, adjust weights in `SpatialNavigation.swift`:

```swift
// Current: secondaryAxisDistance * 2.5
// If too strict: try 2.0
// If too loose: try 3.0
```

**Step 6: Commit any fixes**

```bash
git add ZAPLR/Core/SpatialNavigation.swift
git commit -m "fix: adjust spatial navigation weights for better UX"
```

---

### Task 4: Remove Linear Navigation (Cleanup)

**Files:**
- Modify: `ZAPLR/UI/OverlayWindow.swift:658-664`

**Step 1: Remove legacy moveSelection function**

In `ZAPLR/UI/OverlayWindow.swift`, delete the old `moveSelection(by:)` function:

```swift
/// Legacy linear navigation (kept for reference, can be removed later)
func moveSelection(by offset: Int) {
    guard !results.isEmpty else { return }
    selectedIndex = (selectedIndex + offset + results.count) % results.count
    updateHighlights()
    moveCursorToElement(results[selectedIndex].element)
}
```

**Step 2: Build to confirm no references**

Run: `./build.sh`

Expected: Build succeeds (no compilation errors about missing function)

**Step 3: Commit**

```bash
git add ZAPLR/UI/OverlayWindow.swift
git commit -m "refactor: remove linear navigation, spatial is now primary"
```

---

### Success Criteria

✅ Arrow keys (Up/Down/Left/Right) navigate spatially based on screen position
✅ Navigation prefers aligned elements (same column/row)
✅ Pressing arrow with no candidates in that direction keeps current selection
✅ First arrow press from no selection chooses logical starting point
✅ Works correctly with filtered results
✅ No crashes, smooth UX

---

### Notes for Implementation

- The spatial algorithm is pure and testable - all logic is in `findNextElementIndex`
- Weights can be tuned: currently 2.5x for alignment, 1.0x for distance
- Initial selection uses screen coordinates (top-left vs bottom-right)
- Debug logs help verify behavior: look for "🎯 Spatial nav" messages
- The algorithm handles overlapping elements naturally via midpoint comparison
