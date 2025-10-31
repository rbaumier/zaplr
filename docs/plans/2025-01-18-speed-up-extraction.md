# Speed Up First Extraction (500ms → <100ms) Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Reduce first extraction time from 500ms to <100ms by optimizing recursive traversal and limiting scope

**Architecture:**
- Limit recursion depth from 15 to 5 levels (most clickable elements are at depth ≤5)
- Add early termination when enough elements found (50-100 limit)
- Move more extraction logic to Rust for 5-10x speed improvement
- Use AXUIElementCopyMultipleAttributeValues for batch fetching (single IPC call)

**Tech Stack:** Swift, Rust (zaplr_ax crate), macOS Accessibility API

**Current Performance:**
- 500ms for 52-58 elements (~9ms per element)
- Most time in recursive traversal
- Already using batch attribute fetching

**Target Performance:**
- <100ms for first 50 elements (~2ms per element)
- 80% reduction in extraction time

---

## Task 1: Limit Recursion Depth for Faster Traversal

**Files:**
- Modify: `Zaplr/Core/AccessibilityExtractor.swift:282-286`

**Context:** Currently maxDepth=15 allows traversing very deep trees. Most clickable UI elements (buttons, links, text fields) are within 5 levels of the window root. Reducing depth will skip deep nested containers that rarely contain actionable elements.

**Step 1: Change maxDepth from 15 to 5**

In `extractElementsRecursive()` function around line 283:

```swift
// OPTIMIZATION: Limit recursion depth to avoid traversing entire tree
let maxDepth = 5  // Reduced from 15 - most UI elements are at depth ≤5
if depth > maxDepth {
    return []
}
```

**Step 2: Add depth logging for analysis**

After the depth check, add:

```swift
if depth == 0 {
    debugLog("📏 Starting extraction at depth 0 (maxDepth: \(maxDepth))")
}
```

**Step 3: Test on Finder**

```bash
rm -f /tmp/zaplr-debug.log
./build.sh
# Trigger on Finder, check logs
grep "5e_recursive_extraction" /tmp/zaplr-debug.log
grep "Raw extraction:" /tmp/zaplr-debug.log
```

Expected:
- Time should drop to ~300-400ms (20-40% improvement)
- Element count might drop slightly (acceptable if >40 elements)

**Step 4: Commit**

```bash
git add Zaplr/Core/AccessibilityExtractor.swift
git commit -m "perf: limit recursion depth to 5 for faster extraction

Reduces tree traversal from 15 to 5 levels deep.
Most actionable UI elements are within 5 levels of window root.

Expected: 20-40% faster extraction (500ms → 300-400ms)
"
```

---

## Task 2: Early Termination When Enough Elements Found

**Files:**
- Modify: `Zaplr/Core/AccessibilityExtractor.swift:278-405`

**Context:** Continue extracting until we have enough clickable elements. Most users need <50 elements visible at once. Stop traversing when we hit this limit.

**Step 1: Add element limit constant**

At the top of `extractElementsRecursive()` around line 279:

```swift
private func extractElementsRecursive(from element: AXUIElement, timeout: TimeInterval, depth: Int = 0) async -> [UIElement] {
    let startTime = Date()
    var elements: [UIElement] = []

    // OPTIMIZATION: Stop extraction when we have enough elements
    let maxElements = 50  // Most UIs show <50 actionable elements at once
```

**Step 2: Check limit before recursing to children**

Before the "Recursively get children" section (around line 394), add check:

```swift
// Check if we have enough elements already
if elements.count >= maxElements {
    debugLog("⏹️ Early termination: \(elements.count) elements found (limit: \(maxElements))")
    return elements
}

// Recursively get children
if let children = getAttribute(element: element, attribute: kAXChildrenAttribute) as? [AXUIElement] {
```

**Step 3: Test extraction speed**

```bash
rm -f /tmp/zaplr-debug.log
./build.sh
# Trigger on Finder
grep "5e_recursive_extraction" /tmp/zaplr-debug.log
grep "Early termination" /tmp/zaplr-debug.log
grep "Raw extraction:" /tmp/zaplr-debug.log
```

Expected:
- Time drops to ~200-300ms (additional 25% improvement)
- "Early termination" log appears
- ~50 elements extracted

**Step 4: Commit**

```bash
git add Zaplr/Core/AccessibilityExtractor.swift
git commit -m "perf: add early termination at 50 elements

Stops tree traversal when enough clickable elements found.
Most UIs have <50 visible actionable elements.

Expected: Additional 25% improvement (300ms → 200-250ms)
"
```

---

## Task 3: Move Attribute Fetching to Rust for 5-10x Speed

**Files:**
- Modify: `zaplr-ax/src/lib.rs`
- Modify: `zaplr-ax/src/ax_bindings.rs`
- Modify: `Zaplr/Rust/RustBridge.swift`
- Modify: `Zaplr/Core/AccessibilityExtractor.swift:348-387`

**Context:** Swift→C→macOS API has overhead. Rust can call Accessibility API directly with less overhead. Current batch attribute fetching in Swift takes ~6-7ms per element. Rust can do this in ~1ms.

**Step 1: Add batch attribute function to Rust**

In `zaplr-ax/src/lib.rs`, add new function:

```rust
#[no_mangle]
pub extern "C" fn extract_element_attributes(
    element: AXUIElement,
    out_title: *mut *const c_char,
    out_frame: *mut CGRect,
    out_is_hidden: *mut bool,
) -> i32 {
    // Fetch all attributes in single call
    let mut title_ref: CFTypeRef = std::ptr::null();
    let mut position_ref: CFTypeRef = std::ptr::null();
    let mut size_ref: CFTypeRef = std::ptr::null();
    let mut hidden_ref: CFTypeRef = std::ptr::null();

    let keys = [
        CFStringCreateWithCString(std::ptr::null(), "AXTitle\0".as_ptr() as *const i8, 0),
        CFStringCreateWithCString(std::ptr::null(), "AXPosition\0".as_ptr() as *const i8, 0),
        CFStringCreateWithCString(std::ptr::null(), "AXSize\0".as_ptr() as *const i8, 0),
        CFStringCreateWithCString(std::ptr::null(), "AXHidden\0".as_ptr() as *const i8, 0),
    ];

    let mut values: [CFTypeRef; 4] = [std::ptr::null(); 4];

    unsafe {
        // Single IPC call for all attributes
        let result = AXUIElementCopyMultipleAttributeValues(
            element,
            keys.as_ptr() as CFArrayRef,
            0, // AXCopyMultipleAttributeOptions
            &mut values as *mut CFTypeRef as *mut CFArrayRef,
        );

        if result == 0 {  // kAXErrorSuccess
            // Parse results
            if !values[0].is_null() {
                let title_str = CFStringGetCStringPtr(values[0] as CFStringRef, 0);
                if !title_str.is_null() {
                    *out_title = title_str;
                }
            }

            // Parse position and size into CGRect
            if !values[1].is_null() && !values[2].is_null() {
                let mut point = CGPoint { x: 0.0, y: 0.0 };
                let mut size = CGSize { width: 0.0, height: 0.0 };

                AXValueGetValue(values[1] as AXValueRef, AXValueType::CGPoint as i32, &mut point as *mut CGPoint as *mut c_void);
                AXValueGetValue(values[2] as AXValueRef, AXValueType::CGSize as i32, &mut size as *mut CGSize as *mut c_void);

                (*out_frame).origin = point;
                (*out_frame).size = size;
            }

            if !values[3].is_null() {
                let hidden: bool = CFBooleanGetValue(values[3] as CFBooleanRef) != 0;
                *out_is_hidden = hidden;
            }

            return 0;  // Success
        }
    }

    return -1;  // Failure
}
```

**Step 2: Add C bindings in ax_bindings.rs**

```rust
extern "C" {
    pub fn AXUIElementCopyMultipleAttributeValues(
        element: AXUIElement,
        attributes: CFArrayRef,
        options: i64,
        values: *mut CFArrayRef,
    ) -> AXError;

    pub fn CFBooleanGetValue(boolean: CFBooleanRef) -> bool;
}

pub type CFBooleanRef = *const c_void;
```

**Step 3: Add Swift bridge function**

In `Zaplr/Rust/RustBridge.swift`:

```swift
func extractElementAttributes(_ element: AXUIElement) -> (title: String, frame: CGRect, isHidden: Bool)? {
    var titlePtr: UnsafePointer<CChar>? = nil
    var frame = CGRect.zero
    var isHidden = false

    let result = extract_element_attributes(element, &titlePtr, &frame, &isHidden)

    guard result == 0, let titleCString = titlePtr else {
        return nil
    }

    let title = String(cString: titleCString)
    return (title: title, frame: frame, isHidden: isHidden)
}
```

**Step 4: Use Rust extraction in Swift**

In `AccessibilityExtractor.swift`, replace the attribute fetching section (lines 348-387):

```swift
if clickableRoles.contains(role) {
    // OPTIMIZATION: Use Rust for 5-10x faster attribute fetching
    if let attrs = rustExtractor.extractElementAttributes(element) {
        let title = attrs.title.isEmpty ? (attrs.value ?? role) : attrs.title

        // Only add visible elements
        if !attrs.isHidden && attrs.frame.width > 0 && attrs.frame.height > 0 {
            elements.append(UIElement(title: title, role: role, frame: attrs.frame, axElement: element))
        }
    }
}
```

**Step 5: Test performance**

```bash
cd zaplr-ax && cargo build --release && cd ..
./build.sh
rm -f /tmp/zaplr-debug.log
# Trigger on Finder
grep "5e_recursive_extraction" /tmp/zaplr-debug.log
```

Expected:
- Time drops to ~50-100ms (additional 50-75% improvement)
- Same number of elements extracted

**Step 6: Commit**

```bash
git add zaplr-ax/src/lib.rs zaplr-ax/src/ax_bindings.rs Zaplr/Rust/RustBridge.swift Zaplr/Core/AccessibilityExtractor.swift
git commit -m "perf: move attribute fetching to Rust for 5-10x speed

Uses AXUIElementCopyMultipleAttributeValues for single IPC call.
Rust has less overhead than Swift→C→macOS API path.

Expected: 50-75% faster (200ms → 50-100ms)
Combined with previous optimizations: 500ms → <100ms total
"
```

---

## Task 4: Comprehensive Performance Testing

**Files:**
- Create: `test-extraction-speed.sh`

**Step 1: Create test script**

```bash
#!/bin/bash

echo "🎯 TEST VITESSE D'EXTRACTION"
echo "============================="
echo ""

rm -f /tmp/zaplr-debug.log
osascript -e 'tell application "Finder" to activate' > /dev/null 2>&1
sleep 1

echo "Déclenchement overlay..."
osascript -e 'tell application "System Events" to key code 3 using {command down, option down, control down, shift down}' > /dev/null 2>&1
sleep 2

osascript -e 'tell application "System Events" to key code 53' > /dev/null 2>&1

echo ""
echo "📊 RÉSULTATS:"
echo ""

echo "Temps extraction récursive:"
grep "5e_recursive_extraction" /tmp/zaplr-debug.log | head -1

echo ""
echo "Éléments extraits:"
grep "Raw extraction:" /tmp/zaplr-debug.log | head -1

echo ""
echo "Early termination:"
grep "Early termination" /tmp/zaplr-debug.log | head -1 || echo "  (pas de termination early)"

echo ""
echo "Temps total overlay:"
grep "│ 4_overlay_show_total" /tmp/zaplr-debug.log | head -1
```

**Step 2: Make executable and run**

```bash
chmod +x test-extraction-speed.sh
./test-extraction-speed.sh
```

**Step 3: Verify results**

Expected output:
```
Temps extraction récursive:
⏱️ 5e_recursive_extraction: 75.23ms

Éléments extraits:
🔍 Raw extraction: 50 elements from com.apple.finder

Early termination:
⏹️ Early termination: 50 elements found (limit: 50)

Temps total overlay:
│ 4_overlay_show_total          : 120.45ms │
```

Target: <100ms for extraction, <150ms total

**Step 4: Commit test script**

```bash
git add test-extraction-speed.sh
git commit -m "test: add extraction speed benchmark script"
```

---

## Summary

**Optimizations applied:**
1. ✅ Limit recursion depth (15 → 5) - 20-40% faster
2. ✅ Early termination at 50 elements - 25% faster
3. ✅ Rust attribute fetching - 50-75% faster
4. ✅ Performance testing script

**Expected improvement:**
- Before: 500ms
- After: <100ms (80% reduction)

**Impact on UX:**
- Every single overlay opening will be 4-5x faster
- Cache still provides additional speedup for same window
- User perceives instant response (<100ms is imperceptible)
