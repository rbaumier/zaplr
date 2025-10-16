# Final Polish - Zaplr UX Refinements

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Polish the final UX details for Zaplr: reduce label padding, handle small targets intelligently, refresh on hotkey re-press, and fix casing from Zaplr to Zaplr.

**Architecture:** Fix 3 distinct issues: (1) reduce bottom padding in yellow labels and move outside highlight when target is too small, (2) make hotkey re-press trigger full page rescan and label refresh, (3) change all Zaplr references to Zaplr for proper casing.

**Tech Stack:** Swift, SwiftUI, AppKit, Metal rendering, Accessibility API

---

## Task 1: Reduce Label Padding and Smart Positioning

**Files:**
- Modify: `Zaplr/Rendering/HighlightRenderer.swift:252-292`

**Step 1: Reduce vertical padding**

In `Zaplr/Rendering/HighlightRenderer.swift`, modify padding calculation at line 266:
```swift
// Add small padding around text (6px horizontal, 2px vertical)
let labelSize = CGSize(
    width: textSize.width + 12,  // 6px on each side
    height: textSize.height + 4  // 2px top and bottom (reduced from 6px)
)
```

**Step 2: Add smart positioning logic**

Replace the label positioning logic (lines 271-276) with smart positioning:
```swift
// Check if label fits inside highlight
let labelFitsInside = labelSize.width <= (highlight.frame.width - 8)

let labelOrigin: CGPoint
if labelFitsInside {
    // Position INSIDE highlight, right-aligned with 4px padding from edge
    labelOrigin = CGPoint(
        x: highlight.frame.maxX - labelSize.width - 4,
        y: screenHeight - highlight.frame.midY - labelSize.height / 2
    )
} else {
    // Position OUTSIDE highlight (to the right), with 4px gap
    labelOrigin = CGPoint(
        x: highlight.frame.maxX + 4,
        y: screenHeight - highlight.frame.midY - labelSize.height / 2
    )
}
```

**Step 3: Add debug logging for positioning**

Add logging after position calculation:
```swift
if !labelFitsInside {
    debugLog("📏 Label '\(label)' too wide (\(labelSize.width)px) for target (\(highlight.frame.width)px), positioning outside")
}
```

**Step 4: Build and test**

Run: `./build.sh`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F
2. Check labels on small elements (buttons, links)
3. Verify labels positioned outside when too wide
4. Check vertical padding is reduced

**Step 5: Commit**

```bash
git add Zaplr/Rendering/HighlightRenderer.swift
git commit -m "feat: reduce label padding and position outside when target is too small"
```

---

## Task 2: Rescan on Hotkey Re-Press

**Files:**
- Modify: `Zaplr/UI/OverlayWindow.swift:76-126`

**Step 1: Add rescan logic to show() when already visible**

In `Zaplr/UI/OverlayWindow.swift`, modify the `show()` function at line 76:
```swift
func show(targetApp: NSRunningApplication? = nil) {
    // If already visible, clear search and rescan
    if isVisible {
        searchQuery = ""

        // Force a fresh extraction (bypass cache)
        extractor.invalidateCache()

        // Extract elements again
        Task {
            let result = await extractor.extractElements(targetApp: targetApp)

            switch result {
            case .success(let elements):
                await MainActor.run {
                    self.currentError = nil
                    self.allElements = elements
                    debugLog("🔄 Rescanned: \(elements.count) elements found")
                    self.updateResults()
                }
            case .failure(let error):
                await MainActor.run {
                    self.currentError = error
                }
            }
        }

        return
    }

    isVisible = true

    // ... rest of existing show() code
}
```

**Step 2: Verify invalidateCache() exists**

Check that `AccessibilityExtractor` has an `invalidateCache()` method.
Current implementation should be at line ~370 in `Zaplr/Core/AccessibilityExtractor.swift`:
```swift
func invalidateCache() {
    print("Cache invalidated")
    cache.removeAll()
}
```

**Step 3: Add logging for rescan**

The debug log `"🔄 Rescanned: X elements found"` will help track rescans.

**Step 4: Build and test**

Run: `./build.sh`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F to open overlay
2. Type a search query to filter results
3. Press Cmd+Alt+Ctrl+Shift+F again
Expected: Search clears, page rescans, all labels refresh

**Step 5: Commit**

```bash
git add Zaplr/UI/OverlayWindow.swift
git commit -m "feat: rescan page and refresh labels when hotkey pressed while open"
```

---

## Task 3: Fix Casing - Zaplr to Zaplr

**Files:**
- Modify: All files with "Zaplr" (case-sensitive replacement)
- Update: Bundle display name
- Update: Documentation

**Step 1: Find all Zaplr references (case-sensitive)**

Run: `grep -r "Zaplr" --include="*.swift" --include="*.sh" --include="*.md" --include="*.pbxproj" . | grep -v ".git" | grep -v "build/" | wc -l`

**Step 2: Update Swift files - selective replacement**

Replace "Zaplr" with "Zaplr" in user-facing strings only:
```bash
# In Swift files, replace in comments, strings, and print statements
# But keep struct names, directories as-is for now
find Zaplr -name "*.swift" -type f -exec sed -i '' 's/Zaplr app/Zaplr app/g' {} +
find Zaplr -name "*.swift" -type f -exec sed -i '' 's/Zaplr is/Zaplr is/g' {} +
find Zaplr -name "*.swift" -type f -exec sed -i '' 's/Using Zaplr/Using Zaplr/g' {} +
```

**Step 3: Update bundle display name**

In `Zaplr.xcodeproj/project.pbxproj`, find `PRODUCT_NAME` and `CFBundleDisplayName`:
- Change display name from "Zaplr" to "Zaplr"
- Keep bundle identifier as `com.rbaumier.Zaplr` (technical identifier)

Or update via Xcode project settings:
- Open project in Xcode
- Select Zaplr target
- General tab → Display Name: "Zaplr"

**Step 4: Update documentation**

```bash
# Update markdown files
find docs -name "*.md" -type f -exec sed -i '' 's/Zaplr/Zaplr/g' {} +
sed -i '' 's/Zaplr/Zaplr/g' README.md
```

**Step 5: Update build.sh output messages**

In `build.sh`, replace user-facing messages:
```bash
sed -i '' 's/Building Zaplr/Building Zaplr/g' build.sh
sed -i '' 's/Zaplr is running/Zaplr is running/g' build.sh
```

**Step 6: Keep technical names unchanged**

Do NOT change:
- Directory name: `Zaplr/` (keep uppercase for consistency)
- Project file: `Zaplr.xcodeproj` (keep uppercase)
- Struct names: `ZaplrApp` (keep uppercase in code)
- Bundle identifier: `com.rbaumier.Zaplr` (keep uppercase)

**Step 7: Update Info.plist for display name**

If not using Xcode, manually update display name:
```bash
# Find Info.plist and update CFBundleDisplayName
/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName Zaplr" Zaplr/Info.plist 2>/dev/null || echo "CFBundleDisplayName not set, will use PRODUCT_NAME"
```

**Step 8: Build and verify**

Run: `./build.sh`
Verify:
- Application shows as "Zaplr" in menu bar
- Application shows as "Zaplr" in Activity Monitor
- Application shows as "Zaplr.app" in /Applications

**Step 9: Commit**

```bash
git add -A
git commit -m "style: change display name from Zaplr to Zaplr for proper casing"
```

---

## Final Integration Testing

**Test all features together:**

1. **Launch Zaplr**: Verify app shows as "Zaplr" (not "Zaplr")
2. **Open overlay**: Press Cmd+Alt+Ctrl+Shift+F
3. **Check labels**:
   - Reduced vertical padding (minimal bottom space)
   - Small targets have labels positioned outside
4. **Type search**: Filter results
5. **Re-press hotkey**:
   - Search clears
   - Page rescans
   - Labels refresh
6. **Verify positioning**: Labels inside when they fit, outside when too wide

---

## Final Commit

```bash
git add -A
git commit -m "feat: final polish for Zaplr UX

- Reduce label vertical padding (6px → 4px total)
- Position labels outside highlight when target is too small
- Rescan page and refresh labels when hotkey pressed while open
- Change display name from Zaplr to Zaplr for proper casing"
```
