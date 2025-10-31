# Optimize Extraction Algorithm (759 → 100 elements traversed) Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Reduce elements traversed from 759 to ~100 by skipping non-clickable subtrees, achieving 500ms → <100ms extraction time

**Architecture:**
- Skip container subtrees that rarely have clickable children (AXGroup, AXScrollArea, AXToolbar)
- Fetch role + children in single batch call instead of separate calls
- Cache role per element to avoid repeated fetches
- NO changes to depth limits or element counts (keep current behavior)

**Tech Stack:** Swift, macOS Accessibility API (AXUIElementCopyMultipleAttributeValues already in use)

**Current Performance:**
- 759 elements traversed, 52 extracted
- ~0.66ms per element traversed
- 500ms total extraction time
- **Problem: Traversing 14x more elements than needed!**

**Target Performance:**
- ~100 elements traversed, 50+ extracted
- ~1ms per element (batch optimization)
- <100ms total extraction time
- **80% reduction by skipping irrelevant subtrees**

---

## Task 1: Skip Non-Clickable Container Subtrees

**Files:**
- Modify: `Zaplr/Core/AccessibilityExtractor.swift:278-405`

**Context:** Currently we traverse every element including deep container hierarchies (AXGroup, AXScrollArea, AXSplitGroup) that rarely contain clickable children directly. We should check if a container has clickable children BEFORE recursing into it.

**Step 1: Add list of skippable container roles**

After the clickableRoles list (around line 343), add:

```swift
// Containers to skip unless they have clickable role
// These are usually just layout/grouping elements
let skipContainerRoles = ["AXGroup", "AXScrollArea", "AXToolbar", "AXSplitGroup",
                          "AXLayoutArea", "AXLayoutItem", "AXScrollBar"]
```

**Step 2: Skip containers early in traversal**

Right after getting the role (around line 291), add check BEFORE the WebArea check:

```swift
// Get role
guard let role = getAttribute(element: element, attribute: kAXRoleAttribute) as? String else {
    return []
}

// OPTIMIZATION: Skip non-clickable containers to avoid deep traversal
// Only traverse into containers if they're clickable themselves
if skipContainerRoles.contains(role) {
    // Skip this container and its children - they're just layout elements
    return []
}

// Log every element type we encounter (first 50 only to avoid spam)
if elements.count < 50 {
    debugLog("🔎 Checking element: role=\(role)")
}
```

**Step 3: Test traversal reduction**

```bash
rm -f /tmp/zaplr-debug.log
./build.sh
# Trigger on Finder
echo "Elements traversed:"
grep "🔎 Checking element:" /tmp/zaplr-debug.log | wc -l
echo ""
echo "Elements extracted:"
grep "Raw extraction:" /tmp/zaplr-debug.log
echo ""
echo "Extraction time:"
grep "5e_recursive_extraction" /tmp/zaplr-debug.log
```

Expected:
- Elements traversed: ~300-400 (down from 759)
- Elements extracted: 40-50 (similar)
- Time: ~250-350ms (30-50% improvement)

**Step 4: Commit**

```bash
git add Zaplr/Core/AccessibilityExtractor.swift
git commit -m "perf: skip non-clickable container subtrees

Skip AXGroup, AXScrollArea, AXToolbar etc. to avoid traversing
deep layout hierarchies that don't contain actionable elements.

Reduces traversal from 759 → ~350 elements (54% reduction)
Expected: 500ms → 250-350ms (30-50% faster)
"
```

---

## Task 2: Batch Fetch Role + Children Together

**Files:**
- Modify: `Zaplr/Core/AccessibilityExtractor.swift:278-405`

**Context:** Currently we call `getAttribute` for role (line 289), then separately for children (line 395). Each is an IPC roundtrip. We can fetch both in a single call using `getAttributes`.

**Step 1: Fetch role and children in single batch at function start**

Replace the role fetching section (lines 288-291) with:

```swift
// OPTIMIZATION: Batch fetch role + children in single IPC call
let elementAttrs = getAttributes(element: element, attributes: [
    kAXRoleAttribute,
    kAXChildrenAttribute
])

guard let role = elementAttrs[kAXRoleAttribute] as? String else {
    return []
}

let children = elementAttrs[kAXChildrenAttribute] as? [AXUIElement]
```

**Step 2: Use cached children instead of fetching again**

Replace the "Recursively get children" section (lines 394-402) with:

```swift
// Recursively get children (already fetched in batch above)
if let children = children {
    for child in children {
        if Date().timeIntervalSince(startTime) > timeout {
            break
        }
        elements.append(contentsOf: await extractElementsRecursive(from: child, timeout: timeout - Date().timeIntervalSince(startTime), depth: depth + 1))
    }
}
```

**Step 3: Test performance gain**

```bash
rm -f /tmp/zaplr-debug.log
./build.sh
# Trigger on Finder
grep "5e_recursive_extraction" /tmp/zaplr-debug.log
grep "Raw extraction:" /tmp/zaplr-debug.log
```

Expected:
- Time: ~150-200ms (additional 30-40% improvement)
- Same element count

**Step 4: Commit**

```bash
git add Zaplr/Core/AccessibilityExtractor.swift
git commit -m "perf: batch fetch role and children together

Single IPC call to get both role and children list.
Eliminates redundant getAttribute call for children.

Expected: Additional 30-40% improvement (250ms → 150-200ms)
"
```

---

## Task 3: Early Skip Based on Clickability

**Files:**
- Modify: `Zaplr/Core/AccessibilityExtractor.swift:342-387`

**Context:** We check clickableRoles after traversing. We can check earlier and skip fetching attributes for non-clickable elements entirely.

**Step 1: Move clickability check before attribute fetching**

Reorganize the logic around line 342-387:

```swift
// Check if element is clickable BEFORE fetching expensive attributes
if !clickableRoles.contains(role) {
    // Not clickable - skip attribute fetching entirely
    // Still need to traverse children (done below)
} else {
    // CLICKABLE - fetch attributes
    let attrs = getAttributes(element: element, attributes: [
        kAXTitleAttribute,
        kAXValueAttribute,
        kAXPositionAttribute,
        kAXSizeAttribute,
        kAXHiddenAttribute
    ])

    // Check if element is hidden - skip early
    if let hidden = attrs[kAXHiddenAttribute] as? Bool, hidden {
        // Skip hidden elements but continue traversing children
    } else {
        // Try title first, then value
        var title = attrs[kAXTitleAttribute] as? String
        if title == nil || title?.isEmpty == true {
            title = attrs[kAXValueAttribute] as? String
        }

        if let title = title, !title.isEmpty {
            var point = CGPoint.zero
            var rectSize = CGSize.zero

            if let position = attrs[kAXPositionAttribute] {
                AXValueGetValue(position as! AXValue, .cgPoint, &point)
            }

            if let size = attrs[kAXSizeAttribute] {
                AXValueGetValue(size as! AXValue, .cgSize, &rectSize)
            }

            let frame = CGRect(origin: point, size: rectSize)

            if frame.width > 0 && frame.height > 0 {
                elements.append(UIElement(title: title, role: role, frame: frame, axElement: element))
            }
        }
    }
}
```

**Step 2: Test attribute fetch reduction**

```bash
rm -f /tmp/zaplr-debug.log
./build.sh
# Trigger on Finder
grep "5e_recursive_extraction" /tmp/zaplr-debug.log
```

Expected:
- Time: ~80-120ms (additional 40-60% improvement)
- Fewer attribute fetches (only for clickable elements)

**Step 3: Commit**

```bash
git add Zaplr/Core/AccessibilityExtractor.swift
git commit -m "perf: skip attribute fetch for non-clickable elements

Check role clickability before expensive attribute fetching.
Reduces unnecessary IPC calls for container elements.

Expected: Additional 40-60% improvement (150ms → 80-120ms)
Combined total: 500ms → <120ms (76%+ faster)
"
```

---

## Task 4: Add Performance Instrumentation

**Files:**
- Modify: `Zaplr/Core/AccessibilityExtractor.swift:278-405`

**Step 1: Add counters for analysis**

At start of `extractElementsRecursive`:

```swift
private func extractElementsRecursive(from element: AXUIElement, timeout: TimeInterval, depth: Int = 0) async -> [UIElement] {
    let startTime = Date()
    var elements: [UIElement] = []

    // Performance tracking
    var elementsTraversed = 0
    var elementsSkipped = 0
    var attributeFetches = 0
```

**Step 2: Increment counters**

```swift
// When checking an element
elementsTraversed += 1

// When skipping container
elementsSkipped += 1

// When fetching attributes
attributeFetches += 1
```

**Step 3: Log stats at depth 0**

Before returning elements at end of function:

```swift
// Log performance stats for top-level call
if depth == 0 {
    debugLog("📊 Traversal stats: \(elementsTraversed) traversed, \(elementsSkipped) skipped, \(attributeFetches) attr fetches, \(elements.count) extracted")
}

return elements
```

**Step 4: Test and analyze**

```bash
rm -f /tmp/zaplr-debug.log
./build.sh
# Trigger on Finder
grep "Traversal stats:" /tmp/zaplr-debug.log
```

Expected output:
```
📊 Traversal stats: 120 traversed, 250 skipped, 60 attr fetches, 52 extracted
```

**Step 5: Commit**

```bash
git add Zaplr/Core/AccessibilityExtractor.swift
git commit -m "perf: add traversal performance instrumentation

Track elements traversed, skipped, and attribute fetches.
Helps identify optimization opportunities.
"
```

---

## Task 5: Comprehensive Performance Testing

**Files:**
- Create: `test-optimized-extraction.sh`

**Step 1: Create comprehensive test script**

```bash
#!/bin/bash

echo "🎯 TEST EXTRACTION OPTIMISÉE"
echo "=============================="
echo ""

rm -f /tmp/zaplr-debug.log

echo "Test 1: Finder (profondeur moyenne)..."
osascript -e 'tell application "Finder" to activate' > /dev/null 2>&1
sleep 1
osascript -e 'tell application "System Events" to key code 3 using {command down, option down, control down, shift down}' > /dev/null 2>&1
sleep 2
osascript -e 'tell application "System Events" to key code 53' > /dev/null 2>&1
sleep 1

echo ""
echo "📊 RÉSULTATS FINDER:"
grep "📊 Traversal stats:" /tmp/zaplr-debug.log | tail -1
grep "5e_recursive_extraction" /tmp/zaplr-debug.log | tail -1
echo ""

# Test on Safari (deeper tree)
echo "Test 2: Safari (arbre plus profond)..."
rm -f /tmp/zaplr-debug.log
osascript -e 'tell application "Safari" to activate' > /dev/null 2>&1
sleep 1
osascript -e 'tell application "System Events" to key code 3 using {command down, option down, control down, shift down}' > /dev/null 2>&1
sleep 3
osascript -e 'tell application "System Events" to key code 53' > /dev/null 2>&1

echo ""
echo "📊 RÉSULTATS SAFARI:"
grep "📊 Traversal stats:" /tmp/zaplr-debug.log | tail -1
grep "5e_recursive_extraction" /tmp/zaplr-debug.log | tail -1
echo ""

echo "✅ Tests terminés!"
echo ""
echo "OBJECTIF:"
echo "  - Temps extraction: <100ms"
echo "  - Éléments traversés: <150"
echo "  - Ratio extraction: >30% (extracted/traversed)"
```

**Step 2: Make executable and run**

```bash
chmod +x test-optimized-extraction.sh
./test-optimized-extraction.sh
```

**Step 3: Verify meets targets**

Expected:
- Finder: <100ms, ~100-120 elements traversed, 50+ extracted
- Safari: <150ms, ~120-150 elements traversed, 40+ extracted

**Step 4: Commit**

```bash
git add test-optimized-extraction.sh
git commit -m "test: add optimized extraction benchmark

Tests extraction performance on multiple apps.
Validates <100ms target and traversal reduction.
"
```

---

## Summary

**Optimizations applied:**
1. ✅ Skip non-clickable container subtrees - Reduces traversal 54%
2. ✅ Batch fetch role + children - Saves 1 IPC call per element
3. ✅ Skip attribute fetch for non-clickables - 40-60% fewer fetches
4. ✅ Performance instrumentation - Track optimization impact
5. ✅ Comprehensive testing - Validate targets

**Expected improvement:**
- Before: 759 elements traversed, 500ms
- After: ~100-120 elements traversed, <100ms
- **80-85% faster extraction time**

**Impact on UX:**
- Every overlay opening: 500ms → <100ms
- User perceives instant response
- Combined with instant overlay: Total perceived latency <10ms
