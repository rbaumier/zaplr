# Filter Mode: Input Elements Only

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add Option+I shortcut to enter "Input Filter Mode" that shows labels only on text input fields (AXTextField, AXTextArea)

**Architecture:** Add FilterMode enum to track current mode (all/input), update KeyboardEventRouter to handle Option+I toggle, modify ElementSearchService to filter based on mode, add visual tag in SearchView to display current filter

**Tech Stack:** Swift, SwiftUI, macOS Accessibility API (AXTextField, AXTextArea roles)

---

## Task 1: Add FilterMode enum and state management

**Files:**
- Create: `Zaplr/Core/FilterMode.swift`
- Modify: `Zaplr/UI/OverlayWindow.swift` (add filterMode state)

**Step 1: Create FilterMode enum**

Create `Zaplr/Core/FilterMode.swift`:

```swift
import Foundation

/// Filter mode for element visibility
enum FilterMode: String {
    case all = "All"
    case input = "Input"

    /// Human-readable display name
    var displayName: String {
        switch self {
        case .all:
            return "All Elements"
        case .input:
            return "Filter: Input"
        }
    }

    /// Check if element should be visible in this mode
    func shouldShow(element: UIElement) -> Bool {
        switch self {
        case .all:
            return true
        case .input:
            return element.hasAnyRole([.textField, .textArea])
        }
    }
}
```

**Step 2: Add filterMode to OverlayWindow**

In `Zaplr/UI/OverlayWindow.swift`, find the class properties section and add:

```swift
@Published var filterMode: FilterMode = .all
```

**Step 3: Verify compilation**

Run: `./build.sh`

Expected: Build succeeds

**Step 4: Commit**

```bash
git add Zaplr/Core/FilterMode.swift Zaplr/UI/OverlayWindow.swift
git commit -m "feat: add FilterMode enum for input-only filtering"
```

---

## Task 2: Add Option+I keyboard shortcut handling

**Files:**
- Modify: `Zaplr/Services/KeyboardEventRouter.swift`

**Step 1: Read current KeyboardEventRouter structure**

Read `Zaplr/Services/KeyboardEventRouter.swift` to find where keyboard shortcuts are handled.

Look for the section that handles shortcuts (around line 30-50).

**Step 2: Add Option+I handler**

After the rescan hotkey handler (around line 46), add:

```swift
// Option+I - toggle input filter mode
if event.keyCode == 34 && // I key
   event.modifierFlags.contains(.option) &&
   !event.modifierFlags.contains(.command) &&
   !event.modifierFlags.contains(.control) &&
   !event.modifierFlags.contains(.shift) {
    debugLog("🔍 Option+I: Toggle input filter mode")
    overlay.toggleInputFilterMode()
    return nil
}
```

**Step 3: Add toggleInputFilterMode to OverlayWindow**

In `Zaplr/UI/OverlayWindow.swift`, add method:

```swift
func toggleInputFilterMode() {
    filterMode = (filterMode == .all) ? .input : .all
    debugLog("🔍 Filter mode changed to: \(filterMode.rawValue)")

    // Re-filter results with new mode
    applyFilterMode()
}

private func applyFilterMode() {
    // Filter existing results based on mode
    let filteredResults = allResults.filter { result in
        filterMode.shouldShow(element: result.element)
    }

    // Update results
    self.results = filteredResults

    // Reset selection if needed
    if selectedIndex >= filteredResults.count {
        selectedIndex = max(0, filteredResults.count - 1)
    }

    debugLog("🔍 Applied filter mode: \(filterMode.rawValue), \(allResults.count) -> \(filteredResults.count) results")
}
```

**Step 4: Store all results before filtering**

In `Zaplr/UI/OverlayWindow.swift`, add property:

```swift
private var allResults: [SearchResult] = []
```

Find where `results` is updated (search for `self.results =`), and update to:

```swift
self.allResults = newResults
applyFilterMode()
```

**Step 5: Build and test**

Run: `./build.sh`

Expected: Build succeeds

Manual test:
1. Open app with some text fields visible
2. Press hotkey to open overlay
3. Press Option+I
4. Check logs: should see "Toggle input filter mode"

**Step 6: Commit**

```bash
git add Zaplr/Services/KeyboardEventRouter.swift Zaplr/UI/OverlayWindow.swift
git commit -m "feat: add Option+I shortcut to toggle input filter mode"
```

---

## Task 3: Add visual filter tag in search input

**Files:**
- Modify: `Zaplr/UI/SearchView.swift`
- Modify: `Zaplr/UI/OverlayWindow.swift` (pass filterMode to view)

**Step 1: Add filterMode binding to SearchView**

In `SearchView.swift`, add property:

```swift
@Binding var filterMode: FilterMode
```

**Step 2: Add filter tag UI component**

In `SearchView.swift`, create new view component before `SearchView` struct:

```swift
struct FilterModeTag: View {
    let filterMode: FilterMode

    var body: some View {
        if filterMode != .all {
            HStack(spacing: 4) {
                Image(systemName: "line.3.horizontal.decrease.circle.fill")
                    .font(.system(size: 12))
                Text(filterMode.displayName)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(Color.blue.opacity(0.8))
            )
        }
    }
}
```

**Step 3: Add tag to search input**

In `SearchView.swift`, find the `FocusableTextField` section (around line 25) and wrap it in an HStack:

```swift
HStack(spacing: 8) {
    FocusableTextField(
        text: $searchQuery,
        onSubmit: {
            if TestingEnvironment.shared.isTestMode {
                ActionLogger.shared.log("key_pressed", context: ["key": "return"])
            }
            if !results.isEmpty {
                onSelect(results[selectedIndex])
            }
        },
        onSubmitWithModifiers: { modifiers in
            if !results.isEmpty {
                onSelectWithModifiers?(results[selectedIndex], modifiers)
            }
        },
        onNumberKey: { number in
            onNumberKey?(number)
        },
        onPassthroughShortcut: {
            onPassthroughShortcut?()
        },
        onPreferencesRequested: {
            onPreferencesRequested?()
        }
    )
    .focused($focusedField, equals: .searchInput)

    FilterModeTag(filterMode: filterMode)
        .padding(.trailing, 8)
}
.frame(height: 44)
```

**Step 4: Update OverlayWindow to pass filterMode**

In `Zaplr/UI/OverlayWindow.swift`, find where `SearchView` is created and add binding:

Search for `SearchView(` and update to include:

```swift
filterMode: $filterMode,
```

**Step 5: Build and test**

Run: `./build.sh`

Expected: Build succeeds

Manual test:
1. Open overlay
2. Press Option+I
3. Should see blue "Filter: Input" tag appear on right side of search field
4. Press Option+I again
5. Tag should disappear

**Step 6: Commit**

```bash
git add Zaplr/UI/SearchView.swift Zaplr/UI/OverlayWindow.swift
git commit -m "feat: add visual filter mode tag in search input"
```

---

## Task 4: Update element extraction to respect filter mode

**Files:**
- Modify: `Zaplr/Services/ElementSearchService.swift`

**Step 1: Read ElementSearchService to understand extraction flow**

Read `Zaplr/Services/ElementSearchService.swift` to find where elements are extracted and filtered.

**Step 2: Add filterMode parameter to search methods**

Find the main search/extraction method (likely `extractElements` or similar), and add:

```swift
func extractElements(filterMode: FilterMode = .all) -> [UIElement] {
    // ... existing extraction code ...

    // Apply filter mode before returning
    return elements.filter { element in
        filterMode.shouldShow(element: element)
    }
}
```

**Step 3: Update OverlayWindow to pass filterMode during extraction**

In `Zaplr/UI/OverlayWindow.swift`, find where `searchService` extracts elements and update to pass `filterMode`:

```swift
let elements = searchService.extractElements(filterMode: filterMode)
```

**Step 4: Build and test on real page with inputs**

Run: `./build.sh`

Manual test:
1. Open browser with a form (e.g., Google homepage with search box)
2. Open overlay - should see all elements
3. Press Option+I
4. Should see ONLY text input fields labeled
5. Try typing in search - should still work
6. Press Option+I again
7. Should see all elements again

**Step 5: Verify logs**

Check `/tmp/zaplr-debug.log`:

```bash
tail -50 /tmp/zaplr-debug.log | grep -E "(Filter mode|input filter)"
```

Expected: See filter mode changes logged

**Step 6: Commit**

```bash
git add Zaplr/Services/ElementSearchService.swift Zaplr/UI/OverlayWindow.swift
git commit -m "feat: apply filter mode during element extraction"
```

---

## Task 5: Handle edge cases and persistence

**Files:**
- Modify: `Zaplr/UI/OverlayWindow.swift`

**Step 1: Reset filter mode when overlay closes**

In `Zaplr/UI/OverlayWindow.swift`, find the `hide()` method and add:

```swift
func hide() {
    // ... existing hide code ...

    // Reset filter mode when closing
    filterMode = .all
    debugLog("🔍 Reset filter mode to .all on close")
}
```

**Step 2: Test filter mode persists during overlay session**

Manual test:
1. Open overlay
2. Press Option+I (enter input mode)
3. Type in search field
4. Verify filter stays active
5. Press Escape (close overlay)
6. Reopen overlay
7. Verify filter mode is back to .all

**Step 3: Test with no input fields**

Manual test:
1. Open overlay on page/app with NO text inputs (e.g., Finder)
2. Press Option+I
3. Should see "Filter: Input" tag
4. Should see NO elements labeled (empty)
5. Search should still work (show "no results")

**Step 4: Test switching apps while in input mode**

Manual test:
1. Open overlay in browser with inputs, press Option+I
2. Close overlay
3. Switch to different app (e.g., Finder)
4. Open overlay
5. Verify mode is reset to .all

**Step 5: Commit**

```bash
git add Zaplr/UI/OverlayWindow.swift
git commit -m "feat: reset filter mode on overlay close"
```

---

## Task 6: Add documentation and final testing

**Files:**
- Modify: `README.md` or relevant docs

**Step 1: Document Option+I shortcut**

Add to keyboard shortcuts documentation:

```markdown
### Filter Modes

- **Option+I**: Toggle Input Filter Mode
  - Shows labels only on text input fields (text boxes, text areas)
  - Visual tag appears in search field: "Filter: Input"
  - Press again to return to showing all elements
  - Mode automatically resets when overlay closes
```

**Step 2: Final comprehensive test**

Test scenarios:
1. ✅ Option+I toggles filter mode
2. ✅ Visual tag appears/disappears
3. ✅ Only text fields get labels in input mode
4. ✅ Search still works in input mode
5. ✅ CMD+1-5 shortcuts work on filtered results
6. ✅ Mode resets when closing overlay
7. ✅ Works across different apps
8. ✅ Handles edge case of no inputs gracefully

**Step 3: Check debug logs for any warnings**

```bash
grep -E "(⚠️|❌)" /tmp/zaplr-debug.log | tail -20
```

Expected: No critical errors related to filter mode

**Step 4: Final commit**

```bash
git add README.md
git commit -m "docs: document Option+I input filter mode shortcut"
```

---

## Execution Handoff

**Plan saved to:** `docs/plans/2025-11-05-filter-mode-input.md`

**Two execution options:**

**1. Subagent-Driven (this session)** - I dispatch fresh subagent per task, review between tasks

**2. Parallel Session (separate)** - Open new session with executing-plans, batch execution

**Which approach?**

**IMPORTANT:** Follow TDD where applicable - write/verify tests BEFORE implementing. Use systematic-debugging if anything fails. No guessing!
