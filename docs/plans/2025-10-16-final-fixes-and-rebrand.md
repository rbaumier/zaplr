# Final Fixes and Rebrand to ZAPLR Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Fix remaining UX issues and rebrand the application from EKLR to ZAPLR with proper list orientation and centering.

**Architecture:** Fix 6 distinct issues: (1) investigate empty results bug with real-world testing, (2) make yellow label badges auto-sized to text content, (3) fix duplicate element highlighting to show correct individual elements, (4) rename entire app from EKLR to ZAPLR, (5) ensure click outside closes overlay (already implemented but verify), (6) reverse list back to normal order and center overlay window on screen.

**Tech Stack:** Swift, SwiftUI, AppKit, Metal rendering, Accessibility API

---

## Task 1: Auto-Size Yellow Labels to Text Content

**Files:**
- Modify: `EKLR/Rendering/HighlightRenderer.swift:250-280`

**Step 1: Calculate text size dynamically**

In `EKLR/Rendering/HighlightRenderer.swift`, modify `createLabelLayer()` at line 250:
```swift
private func createLabelLayer(for highlight: Highlight, in metalView: MTKView) -> CATextLayer {
    guard let label = highlight.label else {
        fatalError("createLabelLayer called without label")
    }

    let screenHeight = NSScreen.main?.frame.height ?? 0
    let fontSize: CGFloat = 14
    let font = NSFont.boldSystemFont(ofSize: fontSize)

    // Calculate actual text size
    let attributes: [NSAttributedString.Key: Any] = [.font: font]
    let textSize = (label as NSString).size(withAttributes: attributes)

    // Add small padding around text (4px horizontal, 3px vertical)
    let labelSize = CGSize(
        width: textSize.width + 8,
        height: textSize.height + 6
    )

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
    textLayer.fontSize = fontSize
    textLayer.font = font
    textLayer.alignmentMode = .center
    // Black text on yellow background
    textLayer.foregroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)  // Black text
    textLayer.backgroundColor = CGColor(red: 1, green: 0.8, blue: 0, alpha: 0.95)  // Yellow background
    textLayer.cornerRadius = 4
    textLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0

    return textLayer
}
```

**Step 2: Build and test**

Run: `./build.sh`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F
2. Observe label sizes
Expected: Labels are compact, sized to fit text only with minimal padding

**Step 3: Commit**

```bash
git add EKLR/Rendering/HighlightRenderer.swift
git commit -m "fix: auto-size yellow labels to text content with minimal padding"
```

---

## Task 2: Fix Duplicate Element Highlighting - Match Individual Elements

**Files:**
- Modify: `EKLR/Core/AccessibilityExtractor.swift:155-180` (deduplication)
- Modify: `EKLR/UI/OverlayWindow.swift:233-258` (updateResults)

**Problem Analysis:**
Current deduplication removes elements with same title+role+frame. This is correct for deduplication, but when multiple identical elements exist at DIFFERENT positions, we're only keeping the first one. Need to keep all elements even if they have the same title, as long as their positions differ.

**Step 1: Review current deduplication logic**

In `EKLR/Core/AccessibilityExtractor.swift`, the key at line 164 includes frame:
```swift
let key = "\(element.title)|\(element.role)|\(element.frame.origin.x)|\(element.frame.origin.y)|\(element.frame.width)|\(element.frame.height)"
```

This is correct - it should keep elements with same title but different positions.

**Step 2: Add diagnostic logging to verify deduplication**

In `EKLR/Core/AccessibilityExtractor.swift`, enhance logging at line 171:
```swift
} else {
    duplicateCount += 1
    debugLog("🔄 Duplicate found: '\(element.title)' [\(element.role)] at \(element.frame)")
    debugLog("   Key: \(key)")
}
```

**Step 3: Test deduplication with real example**

Run: `echo "" > /tmp/eklr-debug.log`
Manual test:
1. Open GitLab scheduled pipelines page with multiple "Edit pipeline schedule" buttons
2. Press Cmd+Alt+Ctrl+Shift+F
3. Type "edit pipeline"
4. Check how many unique elements are found
Run: `tail -100 /tmp/eklr-debug.log | grep "Edit pipeline"`

**Step 4: If elements are being deduplicated incorrectly, check frame values**

If all "Edit pipeline schedule" elements have identical frames (same x, y, w, h), they ARE duplicates and deduplication is working correctly. The issue would be with GitLab's accessibility tree.

Add floating-point tolerance if needed:
```swift
// Round frame values to avoid floating-point precision issues
let x = round(element.frame.origin.x * 10) / 10
let y = round(element.frame.origin.y * 10) / 10
let w = round(element.frame.width * 10) / 10
let h = round(element.frame.height * 10) / 10
let key = "\(element.title)|\(element.role)|\(x)|\(y)|\(w)|\(h)"
```

**Step 5: Build and test**

Run: `./build.sh`
Run: `echo "" > /tmp/eklr-debug.log`
Test with GitLab page and verify each "Edit pipeline schedule" element has unique frame values in logs.

**Step 6: Commit diagnostic improvements**

```bash
git add EKLR/Core/AccessibilityExtractor.swift
git commit -m "debug: enhance deduplication logging to diagnose duplicate highlighting"
```

---

## Task 3: Reverse List Order and Center Overlay Window

**Files:**
- Modify: `EKLR/UI/SearchView.swift:12-88` (remove list reversal)
- Modify: `EKLR/UI/OverlayWindow.swift:116-168` (center window, remove bottom positioning)

**Step 1: Remove list reversal in SearchView**

In `EKLR/UI/SearchView.swift`, modify the results list section starting at line 19:
```swift
if !results.isEmpty {
    let limitedResults = Array(results.prefix(30))
    // Normal order - index 0 (best match) at top
    let rowHeight: CGFloat = 36
    let padding: CGFloat = 8
    let maxVisibleRows: CGFloat = 10
    let actualRows = min(CGFloat(limitedResults.count), maxVisibleRows)
    let listHeight = actualRows * rowHeight + padding * 2

    ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 4) {
                ForEach(Array(limitedResults.enumerated()), id: \.element.id) { index, result in
                    ResultRow(
                        result: result,
                        isSelected: index == selectedIndex,
                        index: index
                    )
                    .frame(height: rowHeight)
                    .onTapGesture {
                        onSelect(result)
                    }
                    .id(result.id)
                }
            }
            .padding(padding)
        }
        .frame(height: listHeight)
        .background(
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
        )
        .cornerRadius(8)
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .onAppear {
            // Scroll to selected item when overlay opens
            if !results.isEmpty && selectedIndex < results.count {
                proxy.scrollTo(results[selectedIndex].id, anchor: .top)
            }
        }
        .onChange(of: selectedIndex) { newIndex in
            if !results.isEmpty && newIndex < results.count {
                proxy.scrollTo(results[newIndex].id, anchor: .center)
            }
        }
    }
}
```

**Step 2: Update layout to put search at top**

In `EKLR/UI/SearchView.swift`, modify the main VStack to put search field first:
```swift
var body: some View {
    VStack(spacing: 0) {
        // Search input - at TOP now (normal order)
        FocusableTextField(text: $searchQuery, onSubmit: {
            if !results.isEmpty {
                onSelect(results[selectedIndex])
            }
        })
        .frame(height: 44)
        .background(
            VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
        )
        .cornerRadius(8)
        .padding(12)

        // Results list - BELOW search input (normal order)
        if !results.isEmpty {
            // ... existing results code from Step 1
        }

        Spacer()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
}
```

**Step 3: Center overlay window on screen**

In `EKLR/UI/OverlayWindow.swift`, replace `positionWindowAtBottom()` with `centerWindow()`:
```swift
private func centerWindow() {
    guard let window = window, let screen = NSScreen.main else { return }

    // Fixed overlay size - centered on screen
    let overlayWidth: CGFloat = 600
    let overlayHeight: CGFloat = 500

    let screenFrame = screen.visibleFrame
    let x = screenFrame.midX - overlayWidth / 2
    let y = screenFrame.midY - overlayHeight / 2

    window.setFrame(NSRect(x: x, y: y, width: overlayWidth, height: overlayHeight), display: true)
}
```

**Step 4: Update show() to call centerWindow()**

In `EKLR/UI/OverlayWindow.swift`, modify `show()` at line 91:
```swift
// Center window on screen
centerWindow()
```

**Step 5: Remove arrow key inversion comments**

In `EKLR/EKLRApp.swift`, update comments at lines 109-118:
```swift
// Only handle other keys if overlay has results
guard overlayController.results.count > 0 else { return event }

// Arrow keys - normal navigation
if event.keyCode == 125 { // Down arrow key
    overlayController.moveSelection(by: 1)  // Move down in list
    return nil
} else if event.keyCode == 126 { // Up arrow key
    overlayController.moveSelection(by: -1)  // Move up in list
    return nil
}
```

**Step 6: Build and test**

Run: `./build.sh`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F
2. Verify overlay is centered on screen
3. Verify search box is at top
4. Verify results list below search box
5. Verify arrow keys work normally (down = down, up = up)

**Step 7: Commit**

```bash
git add EKLR/UI/SearchView.swift EKLR/UI/OverlayWindow.swift EKLR/EKLRApp.swift
git commit -m "feat: reverse list to normal order and center overlay window on screen"
```

---

## Task 4: Rename Application from EKLR to ZAPLR

**Files:**
- Rename: Project in Xcode
- Modify: `EKLR.xcodeproj/project.pbxproj`
- Modify: All Swift files with "EKLR" references
- Modify: `build.sh`
- Rename: Directory from `EKLR/` to `ZAPLR/`

**Step 1: List all files containing EKLR**

Run: `grep -r "EKLR" --include="*.swift" --include="*.sh" --include="*.pbxproj" . | grep -v ".git" | grep -v "build/" | cut -d: -f1 | sort -u`

**Step 2: Rename project directory**

```bash
git mv EKLR ZAPLR
```

**Step 3: Update all Swift files**

Replace "EKLR" with "ZAPLR" in all Swift files:
```bash
# Find and replace in all Swift files
find ZAPLR -name "*.swift" -type f -exec sed -i '' 's/EKLR/ZAPLR/g' {} +
```

**Step 4: Update build script**

In `build.sh`, replace all EKLR references:
```bash
sed -i '' 's/EKLR/ZAPLR/g' build.sh
```

**Step 5: Rename Xcode project file**

```bash
git mv EKLR.xcodeproj ZAPLR.xcodeproj
```

**Step 6: Update project.pbxproj**

```bash
sed -i '' 's/EKLR/ZAPLR/g' ZAPLR.xcodeproj/project.pbxproj
```

**Step 7: Update workspace and scheme files**

```bash
# Rename workspace if it exists
if [ -d "EKLR.xcworkspace" ]; then
    git mv EKLR.xcworkspace ZAPLR.xcworkspace
    find ZAPLR.xcworkspace -type f -exec sed -i '' 's/EKLR/ZAPLR/g' {} +
fi

# Update schemes
if [ -d "ZAPLR.xcodeproj/xcshareddata/xcschemes" ]; then
    find ZAPLR.xcodeproj/xcshareddata/xcschemes -type f -name "*.xcscheme" -exec sed -i '' 's/EKLR/ZAPLR/g' {} +
    for file in ZAPLR.xcodeproj/xcshareddata/xcschemes/EKLR*.xcscheme; do
        if [ -f "$file" ]; then
            newname=$(echo "$file" | sed 's/EKLR/ZAPLR/')
            git mv "$file" "$newname"
        fi
    done
fi
```

**Step 8: Update any remaining references**

Check for missed references:
```bash
grep -r "EKLR" --include="*.swift" --include="*.sh" --include="*.pbxproj" --include="*.xcscheme" . | grep -v ".git" | grep -v "build/"
```

**Step 9: Build with new name**

Run: `./build.sh`
Expected: Project builds and creates `/Applications/ZAPLR.app`

**Step 10: Update log messages**

Find and replace in log messages:
```bash
find ZAPLR -name "*.swift" -type f -exec sed -i '' 's/eklr-debug\.log/zaplr-debug.log/g' {} +
```

**Step 11: Commit**

```bash
git add -A
git commit -m "refactor: rename application from EKLR to ZAPLR"
```

---

## Task 5: Verify Click Outside Closes Overlay

**Files:**
- Verify: `ZAPLR/UI/OverlayWindow.swift:186-204` (click monitor)
- Verify: `ZAPLR/UI/OverlayWindow.swift:216-231` (hide function)

**Step 1: Review existing implementation**

Check that `installClickOutsideMonitor()` is working correctly.
The implementation from Task 6 should already be in place.

**Step 2: Test click outside behavior**

Run: `./build.sh`
Manual test:
1. Press Cmd+Alt+Ctrl+Shift+F to open overlay
2. Click anywhere outside window
Expected: Overlay closes, highlights hide, search cleared

**Step 3: Verify monitor cleanup**

Check logs:
Run: `tail -20 /tmp/zaplr-debug.log | grep "👆 Click outside"`

**Step 4: If working correctly, document and commit**

If click-outside is working as expected, no code changes needed.

Add comment if needed:
```bash
git commit --allow-empty -m "verify: click outside to close overlay working correctly"
```

---

## Task 6: Investigate Empty Results with Real-World Testing

**Files:**
- Review: `ZAPLR/Core/AccessibilityExtractor.swift` (all extraction logic)
- Add: More diagnostic logging if needed

**Step 1: Reproduce empty results issue**

Manual test:
1. Open various applications (Safari, Chrome, Finder, TextEdit, etc.)
2. Press Cmd+Alt+Ctrl+Shift+F on each
3. Note which apps return empty results
4. Check logs for each case

**Step 2: Analyze logs for empty results**

Run: `tail -200 /tmp/zaplr-debug.log | grep -A 10 "No elements extracted"`

Look for patterns:
- Specific apps that fail?
- WebArea extraction failures?
- Timeout issues?
- Focused window not found?

**Step 3: Add app-specific logging if needed**

If certain apps consistently fail, add targeted logging:
```swift
// In extractElements() after getting bundleIdentifier
debugLog("🎯 Target app: \(focusedApp.bundleIdentifier ?? "unknown")")

// Track what extraction path is taken
if role == "AXWebArea" {
    debugLog("📍 Using WebArea extraction for \(focusedApp.bundleIdentifier ?? "unknown")")
} else {
    debugLog("📍 Using recursive extraction for \(focusedApp.bundleIdentifier ?? "unknown")")
}
```

**Step 4: Check timeout values**

If timeout is the issue, consider increasing it for certain apps:
```swift
// In show() method, adjust timeout
let timeout: TimeInterval = 1.0  // Increase from 0.5s if needed
```

**Step 5: Test and document findings**

Create a document with findings:
```bash
echo "# Empty Results Investigation" > docs/empty-results-findings.md
echo "" >> docs/empty-results-findings.md
echo "## Apps tested:" >> docs/empty-results-findings.md
echo "- Safari: Works / Fails" >> docs/empty-results-findings.md
echo "- Chrome: Works / Fails" >> docs/empty-results-findings.md
echo "- Finder: Works / Fails" >> docs/empty-results-findings.md
```

**Step 6: Commit investigation results**

```bash
git add ZAPLR/Core/AccessibilityExtractor.swift docs/empty-results-findings.md
git commit -m "debug: investigate empty results with real-world app testing"
```

---

## Final Integration Testing

**Test all features together:**

1. **Launch ZAPLR**: Verify app is named ZAPLR (not EKLR)
2. **Open overlay**: Press Cmd+Alt+Ctrl+Shift+F
3. **Verify centered**: Overlay should be centered on screen
4. **Verify layout**: Search box at top, results below
5. **Label sizing**: Yellow labels auto-sized to text
6. **Arrow keys**: Down goes down, up goes up (normal order)
7. **Click outside**: Overlay closes
8. **Multiple elements**: Each identical element highlighted individually
9. **Empty results**: Check logs if no results appear

---

## Final Commit

```bash
git add -A
git commit -m "feat: complete ZAPLR rebrand and final UX fixes

- Auto-size yellow labels to text content
- Fix duplicate element highlighting for individual elements
- Reverse list to normal order (search at top, results below)
- Center overlay window on screen
- Rename application from EKLR to ZAPLR
- Verify click-outside-to-close working
- Investigate empty results with comprehensive logging"
```
