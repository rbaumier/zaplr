# Static Text Selection Feature - Implementation Guide

## Overview
Enable static text elements (AXStaticText) to be searchable and selectable in Zaplr, allowing users to interact with text content and use it in contextual searches.

## Requirements
- Static text elements must be displayed with **blue borders** (not yellow)
- **No labels** for text - the text content itself is visible
- Pressing **Enter** on text should **select all the text**
- **No truncation** - show full text with border around everything
- Text elements should be usable as parent/child in contextual search

## Key Findings from Codebase Analysis
- **AXStaticText is ALREADY extracted** in `Zaplr/Core/Extraction.swift` (line 564 in clickableRoles array)
- The issue is likely in post-processing, display logic, or filtering
- Minimal changes needed to existing extraction infrastructure

## Implementation Changes

### 1. Update UIElement Model
**File:** `Zaplr/Models/UIElement.swift`

Add a computed property to distinguish text elements:
```swift
extension UIElement {
    /// Returns true if this element is static text
    var isStaticText: Bool {
        return role == "AXStaticText"
    }
}
```

### 2. Text Merging in Extraction
**File:** `Zaplr/Core/Extraction.swift`

Add text merging logic after extraction (around line 700, after `processElements`):

```swift
private func mergeConsecutiveTexts(elements: [UIElement]) -> [UIElement] {
    var merged: [UIElement] = []
    var currentTextGroup: [UIElement] = []

    for element in elements {
        if element.role == "AXStaticText" {
            // Check if this text is adjacent to previous text
            if let lastText = currentTextGroup.last {
                let distance = abs(element.frame.minY - lastText.frame.maxY)
                let sameX = abs(element.frame.minX - lastText.frame.minX) < 10

                if distance < 5 && sameX {
                    currentTextGroup.append(element)
                } else {
                    // Not adjacent, flush current group
                    if !currentTextGroup.isEmpty {
                        merged.append(createMergedText(from: currentTextGroup))
                        currentTextGroup = []
                    }
                    currentTextGroup = [element]
                }
            } else {
                currentTextGroup = [element]
            }
        } else {
            // Non-text element, flush any pending text group
            if !currentTextGroup.isEmpty {
                merged.append(createMergedText(from: currentTextGroup))
                currentTextGroup = []
            }
            merged.append(element)
        }
    }

    // Flush final group
    if !currentTextGroup.isEmpty {
        merged.append(createMergedText(from: currentTextGroup))
    }

    return merged
}

private func createMergedText(from texts: [UIElement]) -> UIElement {
    if texts.count == 1 {
        return texts[0]
    }

    // Combine frames
    let combinedFrame = texts.reduce(texts[0].frame) { result, text in
        result.union(text.frame)
    }

    // Combine titles
    let combinedTitle = texts.map { $0.title }.joined(separator: " ")

    // Create merged element (use first element as base)
    var merged = texts[0]
    merged.frame = combinedFrame
    merged.title = combinedTitle
    merged.searchableText = combinedTitle

    return merged
}
```

Call this in `processElements` before returning:
```swift
func processElements(...) async -> [UIElement] {
    // ... existing code ...

    // Before final return
    let processed = await processElementsRecursive(/* ... */)
    return mergeConsecutiveTexts(elements: processed)
}
```

### 3. Update Color Strategy
**File:** `Zaplr/Views/ElementOverlayView.swift`

Modify the border color logic (around line 50-60):
```swift
private func borderColor(for element: UIElement, isHighlighted: Bool) -> NSColor {
    if isHighlighted {
        return NSColor.systemGreen
    } else if element.isStaticText {
        return NSColor.systemBlue  // Blue for text elements
    } else {
        return NSColor.systemYellow  // Yellow for interactive elements
    }
}
```

Update the border drawing code to use this function.

### 4. Update Label Display Logic
**File:** `Zaplr/Views/ElementOverlayView.swift`

Modify label display to skip labels for text elements (around line 100):
```swift
private func shouldShowLabel(for element: UIElement) -> Bool {
    // Don't show labels for static text - the text itself is visible
    return !element.isStaticText
}
```

Use this in the label drawing code:
```swift
// In draw method
if shouldShowLabel(for: element) {
    // Draw label code...
}
```

### 5. Handle Text Selection on Enter
**File:** `Zaplr/Services/ElementActionService.swift`

Add text selection handling in `performAction` method:
```swift
func performAction(on element: UIElement, action: ActionType = .click) async throws {
    // Special handling for static text
    if element.isStaticText && action == .click {
        try await selectAllText(element: element)
        return
    }

    // ... existing action code ...
}

private func selectAllText(element: UIElement) async throws {
    // Try AX API first
    if let axElement = element.axElement {
        if let textRange = axElement.getAttribute(.selectedTextRange) as? CFRange {
            // Select all text using AX API
            let fullRange = CFRange(location: 0, length: element.title.count)
            axElement.setAttribute(.selectedTextRange, value: fullRange)
            return
        }
    }

    // Fallback: Click to focus then Cmd+A
    try await performClick(on: element)
    try await Task.sleep(nanoseconds: 100_000_000) // 100ms

    // Simulate Cmd+A
    let source = CGEventSource(stateID: .hidSystemState)

    // Key down
    let keyDown = CGEvent(keyboardEventSource: source,
                          virtualKey: 0x00,  // 'A' key
                          keyDown: true)
    keyDown?.flags = .maskCommand
    keyDown?.post(tap: .cghidEventTap)

    // Key up
    let keyUp = CGEvent(keyboardEventSource: source,
                        virtualKey: 0x00,  // 'A' key
                        keyDown: false)
    keyUp?.flags = .maskCommand
    keyUp?.post(tap: .cghidEventTap)
}
```

### 6. Ensure FilterMode Includes Text
**File:** `Zaplr/Core/ElementFilter.swift`

Verify the filter modes don't exclude static text:
```swift
enum FilterMode: String {
    case all = "all"
    case input = "input"

    func shouldShow(element: UIElement) -> Bool {
        switch self {
        case .all:
            // Show everything including static text
            return true
        case .input:
            // Only input fields, not static text
            return element.role == "AXTextField" ||
                   element.role == "AXTextArea" ||
                   element.role == "AXComboBox" ||
                   element.role == "AXSearchField"
        }
    }
}
```

### 7. Update Search to Include Text Context
**File:** `Zaplr/Services/ElementSearchService.swift`

The existing contextual search should already work with text elements since they're in the elements array. Verify text elements have proper frames for proximity calculation.

## Testing Plan

1. **Basic Text Display**
   - Open any webpage with text
   - Verify static text shows blue borders
   - Verify no labels appear on text elements
   - Verify full text is visible (no truncation)

2. **Text Selection**
   - Press shortcut on a text element
   - Press Enter
   - Verify all text is selected

3. **Text Merging**
   - Find page with multi-line paragraphs
   - Verify consecutive text lines merge into single element

4. **Contextual Search**
   - Select a text element
   - Search for nearby elements (space-separated query)
   - Example: "Introduction buttons" should find buttons near "Introduction" text

5. **Performance**
   - Test on pages with lots of text
   - Verify no significant slowdown

## Build and Run

```bash
cd /Users/rbaumier/www/zaplr
./build.sh
```

## Important Notes

1. **AXStaticText is already extracted** - we're just improving its display and interaction
2. **No truncation** - always show full text with border around entire text
3. **Blue vs Yellow** - Blue for text, Yellow for interactive elements
4. **Text merging** - Improves UX by treating paragraphs as single elements
5. **Contextual search** - Works automatically once text elements are in the elements array

## Potential Issues to Watch

1. **Performance with many text elements** - Monitor extraction time
2. **Text selection API availability** - Not all apps support AX text selection
3. **Frame calculations for merged text** - Ensure union of frames is correct
4. **Z-order of overlays** - Text borders shouldn't obscure interactive elements

## Code Review Checklist

- [ ] UIElement.isStaticText computed property added
- [ ] Text merging logic implemented in Extraction.swift
- [ ] Blue border color for text in ElementOverlayView
- [ ] Labels hidden for text elements
- [ ] Text selection handling in ElementActionService
- [ ] FilterMode verified to include text
- [ ] Build succeeds without warnings
- [ ] All test scenarios pass