# Label-Based Spatial Navigation Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Navigate icons based on their text label positions instead of icon positions

**Architecture:** Extract StaticText child frames during accessibility extraction, store in UIElement, pass to Rust spatial navigation

**Tech Stack:** Swift (AccessibilityExtractor), Rust (spatial_navigation), swift-bridge FFI

**Context:** Icons often have text labels (StaticText children) positioned near them. Currently spatial navigation uses icon frames, but labels are more intuitive targets for navigation. This has failed multiple times before due to:
- Not extracting label frames during accessibility extraction
- Not passing label frames to spatial navigation
- Not handling missing labels (fallback to icon frame)

---

## Task 1: Add labelFrame field to UIElement

**Files:**
- Modify: `Zaplr/Core/UIElement.swift:111-125`

**Step 1: Add labelFrame optional field**

Add after line 114 (after `let frame: CGRect`):

```swift
struct UIElement {
    let title: String
    let role: String
    let frame: CGRect
    let labelFrame: CGRect?  // Frame of first StaticText child, if exists
    let source: ElementSource
    let isFromMainContent: Bool
```

**Step 2: Update initializers to include labelFrame**

Modify initializer at line 286:

```swift
init(title: String, role: String, frame: CGRect, labelFrame: CGRect? = nil, axElement: AXUIElement, isFromMainContent: Bool) {
    self.title = title
    self.role = role
    self.frame = frame
    self.labelFrame = labelFrame
    self.source = .swift(axElement)
    self.isFromMainContent = isFromMainContent
}
```

Modify initializer at line 295:

```swift
init(title: String, role: String, frame: CGRect, labelFrame: CGRect? = nil, isFromMainContent: Bool) {
    self.title = title
    self.role = role
    self.frame = frame
    self.labelFrame = labelFrame
    self.source = .rust
    self.isFromMainContent = isFromMainContent
}
```

**Step 3: Build to verify no compile errors**

Run: `./build.sh`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Zaplr/Core/UIElement.swift
git commit -m "feat: add labelFrame field to UIElement

Store StaticText child frame for label-based navigation

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 2: Extract labelFrame during accessibility extraction

**Files:**
- Modify: `Zaplr/Core/UIElement.swift:138-174` (hasStaticTextChild method)
- Create new method in UIElement

**Step 1: Add method to extract first StaticText child frame**

Add after `hasStaticTextChild()` method (after line 174):

```swift
/// Get the frame of the first StaticText child
/// Returns nil if no StaticText child exists
/// Used for label-based spatial navigation
func getStaticTextChildFrame() -> CGRect? {
    guard let element = axElement else { return nil }

    // Get children array
    var children: AnyObject?
    let result = AXUIElementCopyAttributeValue(
        element,
        kAXChildrenAttribute as CFString,
        &children
    )

    guard result == .success,
          let childrenArray = children as? [AXUIElement] else {
        return nil
    }

    // Find first StaticText child
    for child in childrenArray {
        var roleValue: AnyObject?
        guard AXUIElementCopyAttributeValue(
            child,
            kAXRoleAttribute as CFString,
            &roleValue
        ) == .success,
              let childRole = roleValue as? String else {
            continue
        }

        if childRole == AXRole.staticText.rawValue {
            // Get frame of this StaticText
            var positionValue: AnyObject?
            var sizeValue: AnyObject?
            AXUIElementCopyAttributeValue(
                child,
                kAXPositionAttribute as CFString,
                &positionValue
            )
            AXUIElementCopyAttributeValue(
                child,
                kAXSizeAttribute as CFString,
                &sizeValue
            )

            var point = CGPoint.zero
            var size = CGSize.zero
            if let positionValue = positionValue {
                AXValueGetValue(positionValue as! AXValue, .cgPoint, &point)
            }
            if let sizeValue = sizeValue {
                AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
            }

            return CGRect(origin: point, size: size)
        }
    }

    return nil
}
```

**Step 2: Build to verify**

Run: `./build.sh`
Expected: Build succeeds

**Step 3: Commit**

```bash
git add Zaplr/Core/UIElement.swift
git commit -m "feat: add getStaticTextChildFrame to extract label frames

Extract first StaticText child frame for navigation

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 3: Call getStaticTextChildFrame during element creation

**Files:**
- Modify: `Zaplr/Core/ElementPropertyExtractor.swift`

**Context:** ElementPropertyExtractor.createUIElement() is where UIElement instances are created from AXUIElement. We need to extract labelFrame here.

**Step 1: Find createUIElement method**

Search for `func createUIElement`:

```bash
grep -n "func createUIElement" Zaplr/Core/ElementPropertyExtractor.swift
```

**Step 2: Modify createUIElement to extract and pass labelFrame**

Before the return statement that creates UIElement, add:

```swift
// Extract label frame if this element has StaticText children
let labelFrame = element.getStaticTextChildFrame()
```

Then modify the UIElement initialization to pass labelFrame:

```swift
return UIElement(
    title: title,
    role: role,
    frame: frame,
    labelFrame: labelFrame,  // Add this parameter
    axElement: axElement,
    isFromMainContent: isFromMainContent
)
```

**Note:** Since ElementPropertyExtractor is referenced from AccessibilityExtractor but I haven't seen its full code, the exact line numbers will need to be determined during implementation. Look for where `UIElement(title:role:frame:axElement:isFromMainContent:)` is called.

**Step 3: Build to verify**

Run: `./build.sh`
Expected: Build succeeds

**Step 4: Test extraction works**

Run app and check debug logs for label frames being extracted.

**Step 5: Commit**

```bash
git add Zaplr/Core/ElementPropertyExtractor.swift
git commit -m "feat: extract labelFrame during element creation

Call getStaticTextChildFrame in createUIElement

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 4: Use labelFrame for spatial navigation

**Files:**
- Modify: `Zaplr/UI/OverlayWindow.swift:519-571` (moveSelectionSpatial method)

**Step 1: Modify moveSelectionSpatial to use labelFrame**

Replace current frame extraction (lines 524-531) with:

```swift
// Extract frames from elements, using labelFrame if available (for label-based navigation)
var rectsX = RustVec<Double>()
var rectsY = RustVec<Double>()
var rectsWidth = RustVec<Double>()
var rectsHeight = RustVec<Double>()

for result in results {
    // Use labelFrame if it exists, otherwise fallback to element frame
    let navigationFrame = result.element.labelFrame ?? result.element.frame

    rectsX.push(value: navigationFrame.origin.x)
    rectsY.push(value: navigationFrame.origin.y)
    rectsWidth.push(value: navigationFrame.size.width)
    rectsHeight.push(value: navigationFrame.size.height)
}
```

**Step 2: Add debug logging**

Add after frame extraction:

```swift
debugLog("🎯 moveSelectionSpatial: Using frames for navigation:")
for (index, result) in results.enumerated() {
    let frame = result.element.labelFrame ?? result.element.frame
    let usingLabel = result.element.labelFrame != nil
    debugLog("   [\(index)] \(result.element.title): \(usingLabel ? "LABEL" : "ICON") frame=\(frame)")
}
```

**Step 3: Build and test**

Run: `./build.sh`
Expected: Build succeeds

Run app and test spatial navigation:
- Navigate between icons with labels - should use label positions
- Navigate between icons without labels - should use icon positions
- Check debug logs confirm correct frames are used

**Step 4: Commit**

```bash
git add Zaplr/UI/OverlayWindow.swift
git commit -m "feat: use labelFrame for spatial navigation

Navigate based on label position when available, fallback to icon

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 5: Handle edge cases and validate

**Files:**
- Test manually with various apps
- Check logs for issues

**Step 1: Test with Safari toolbar icons**

Open Safari, trigger Zaplr, test spatial navigation on toolbar icons:
- Icons with labels (e.g., bookmark icon with "Bookmarks" text)
- Icons without labels (e.g., plain icons)

Expected: Navigation should feel natural, using label positions

**Step 2: Test with Finder sidebar**

Open Finder, trigger Zaplr on sidebar icons:
- Sidebar items have both icon and label
- Navigation should use label positions

Expected: Natural navigation based on visible text labels

**Step 3: Test with Google Search results**

Open Chrome/Safari, search Google, test on result links:
- Links have visible text, no separate labels
- Should fallback to link frame (labelFrame will be nil)

Expected: Navigation works normally

**Step 4: Check for nil labelFrame handling**

Grep logs for any crashes or nil access:

```bash
tail -100 /tmp/zaplr-debug.log | grep -i "label"
```

Expected: No crashes, clean fallback to icon frames

**Step 5: Document findings**

Add notes to plan about any issues discovered.

**Step 6: Commit if any fixes needed**

```bash
git add .
git commit -m "fix: handle edge cases in label-based navigation

[describe any fixes made]

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 6: Update HighlightCoordinator cursor movement

**Files:**
- Modify: `Zaplr/Services/HighlightCoordinator.swift:162-168` (moveCursorToElement)

**Context:** When clicking an element, cursor should move to the label position (if exists), not icon position

**Step 1: Modify moveCursorToElement to use labelFrame**

Replace current implementation:

```swift
/// Move cursor to element (using label position if available)
func moveCursorToElement(_ element: UIElement) {
    // Use labelFrame if available, otherwise use icon frame
    let targetFrame = element.labelFrame ?? element.frame

    let centerPoint = CGPoint(
        x: targetFrame.origin.x + targetFrame.width / 2,
        y: targetFrame.origin.y + targetFrame.height / 2
    )
    CGWarpMouseCursorPosition(centerPoint)

    debugLog("🖱️ moveCursorToElement: target=\(element.title), usingLabel=\(element.labelFrame != nil), position=\(centerPoint)")
}
```

**Step 2: Build and test**

Run: `./build.sh`
Expected: Build succeeds

Test clicking elements - cursor should warp to label center

**Step 3: Commit**

```bash
git add Zaplr/Services/HighlightCoordinator.swift
git commit -m "feat: move cursor to label position when available

Cursor warps to label center instead of icon center

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>"
```

---

## Task 7: Final integration testing

**Step 1: Full rebuild**

```bash
./build.sh
```

Expected: Clean build, no warnings related to labelFrame

**Step 2: Test comprehensive scenarios**

1. **Sidebar navigation (Finder/Xcode):**
   - Icons with text labels positioned to the right
   - Arrow key navigation should target text, not icons
   - Cursor should warp to text on selection

2. **Toolbar navigation (Safari/Chrome):**
   - Toolbar icons with labels below
   - Navigation should use label positions
   - Mixed: some icons with labels, some without

3. **Web navigation (Google Search):**
   - Search result links (no separate labels)
   - Navigation should work normally using link frames

4. **Mixed content:**
   - Page with icons, buttons, and text
   - Some with labels, some without
   - Navigation should be consistent

**Step 3: Verify no regressions**

Check that existing functionality still works:
- Search still finds elements correctly
- Highlights render at correct positions (icon frames)
- Keyboard shortcuts still work
- Contextual search still works

**Step 4: Document any remaining issues**

If issues found, document in pain-point.txt or create follow-up tasks

---

## Verification Checklist

- [ ] UIElement has labelFrame field
- [ ] getStaticTextChildFrame extracts label frames correctly
- [ ] ElementPropertyExtractor calls getStaticTextChildFrame
- [ ] Spatial navigation uses labelFrame when available
- [ ] Spatial navigation falls back to frame when labelFrame is nil
- [ ] Cursor movement uses labelFrame
- [ ] No crashes or nil pointer errors
- [ ] Navigation feels natural with label-based positioning
- [ ] No regressions in existing functionality
- [ ] All commits have descriptive messages

---

## Potential Issues to Watch For

**Issue 1: Multiple StaticText children**
- Some elements might have multiple StaticText children
- Solution: Use first StaticText child (most likely the primary label)

**Issue 2: StaticText outside element bounds**
- Some labels might be positioned outside their parent frame
- Solution: This is fine, we want to use the actual label position

**Issue 3: Very small or zero-sized labelFrames**
- Some StaticText might have invalid frames
- Solution: Validate frame size, fallback to icon frame if invalid

**Issue 4: Performance**
- Extracting labelFrames adds overhead to extraction
- Solution: Monitor extraction time, optimize if needed

**Issue 5: Cache invalidation**
- Cached elements might not have labelFrames
- Solution: Cache should invalidate when accessibility changes

---

## Success Criteria

1. Spatial navigation uses visible text label positions instead of icon positions
2. Navigation feels intuitive and natural
3. No crashes or errors
4. Performance remains acceptable
5. All edge cases handled gracefully
6. User confirms navigation works as expected

---

## Notes for Implementation

- **Default parameter:** Use `labelFrame: CGRect? = nil` in initializers for backward compatibility
- **Debug logging:** Add extensive logging to verify frames are extracted and used correctly
- **Validation:** Check frame validity before using (non-zero size, finite coordinates)
- **Testing:** Test with multiple apps (Finder, Safari, Xcode, Google Chrome)
- **User feedback:** Get user confirmation that navigation feels better before finalizing

