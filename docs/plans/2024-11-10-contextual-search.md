# Contextual Parent-Child Search Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Enable contextual search where space separates parent/child queries (e.g., "zombies comments" finds "comments" near "zombies")

**Architecture:** Rust-based SearchContext manages multi-level search state, FuzzyMatcher handles text matching, proximity scoring ranks by distance

**Tech Stack:** Rust (core logic), Swift/SwiftUI (UI), FFI bridge, fuzzy_matcher crate

---

## Task 1: Create SearchContext Module in Rust

**Files:**
- Create: `Zaplr/Rust/src/extractor/search_context.rs`
- Modify: `Zaplr/Rust/src/extractor/mod.rs`
- Test: `Zaplr/Rust/src/extractor/search_context_test.rs`

**Step 1: Write the failing test**

Create file `Zaplr/Rust/src/extractor/search_context_test.rs`:

```rust
#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_query_segments() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("zombies comments");
        assert_eq!(segments.len(), 2);
        assert_eq!(segments[0], "zombies");
        assert_eq!(segments[1], "comments");
    }

    #[test]
    fn test_single_segment_returns_normal_search() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("zombies");
        assert_eq!(segments.len(), 1);
        assert_eq!(segments[0], "zombies");
    }
}
```

**Step 2: Run test to verify it fails**

Run: `cd Zaplr/Rust && cargo test search_context_test --lib`
Expected: FAIL with "cannot find module search_context"

**Step 3: Write minimal implementation**

Create file `Zaplr/Rust/src/extractor/search_context.rs`:

```rust
use super::fuzzy_matcher::{Rect, MatchResult};
use std::os::raw::c_char;

/// Manages contextual search state for parent-child relationships
pub struct SearchContext {
    segments: Vec<SearchSegment>,
}

/// Represents a single search segment (parent, child, etc.)
pub struct SearchSegment {
    pub query: String,
    pub focused_index: Option<usize>,
}

impl SearchContext {
    pub fn new() -> Self {
        SearchContext {
            segments: Vec::new(),
        }
    }

    pub fn parse_query(&self, query: &str) -> Vec<&str> {
        query.split(' ').collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_query_segments() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("zombies comments");
        assert_eq!(segments.len(), 2);
        assert_eq!(segments[0], "zombies");
        assert_eq!(segments[1], "comments");
    }

    #[test]
    fn test_single_segment_returns_normal_search() {
        let ctx = SearchContext::new();
        let segments = ctx.parse_query("zombies");
        assert_eq!(segments.len(), 1);
        assert_eq!(segments[0], "zombies");
    }
}
```

**Step 4: Add module to mod.rs**

Modify `Zaplr/Rust/src/extractor/mod.rs` to add at the end:

```rust
pub mod search_context;
```

**Step 5: Run test to verify it passes**

Run: `cd Zaplr/Rust && cargo test search_context_test --lib`
Expected: PASS (2 tests)

**Step 6: Commit**

```bash
cd /Users/rbaumier/www/zaplr
git add Zaplr/Rust/src/extractor/search_context.rs Zaplr/Rust/src/extractor/mod.rs
git commit -m "feat: add SearchContext module with query parsing"
```

---

## Task 2: Add Proximity Calculation

**Files:**
- Modify: `Zaplr/Rust/src/extractor/search_context.rs`

**Step 1: Write the failing test**

Add to `search_context.rs` tests section:

```rust
#[test]
fn test_euclidean_distance() {
    let rect1 = Rect { x: 0.0, y: 0.0, width: 10.0, height: 10.0 };
    let rect2 = Rect { x: 30.0, y: 40.0, width: 10.0, height: 10.0 };
    let distance = SearchContext::euclidean_distance(&rect1, &rect2);
    assert!((distance - 50.0).abs() < 0.01); // sqrt(30^2 + 40^2) = 50
}

#[test]
fn test_proximity_score() {
    let rect1 = Rect { x: 0.0, y: 0.0, width: 10.0, height: 10.0 };
    let rect2 = Rect { x: 10.0, y: 0.0, width: 10.0, height: 10.0 };
    let score = SearchContext::calculate_proximity_score(&rect1, &rect2, 1);
    assert!(score > 0.5); // Should be high score for adjacent elements
}
```

**Step 2: Run test to verify it fails**

Run: `cd Zaplr/Rust && cargo test search_context_test::test_euclidean_distance --lib`
Expected: FAIL with "method euclidean_distance not found"

**Step 3: Implement proximity calculations**

Add to `SearchContext` impl in `search_context.rs`:

```rust
impl SearchContext {
    // ... existing methods ...

    /// Calculate euclidean distance between two rectangles (center to center)
    pub fn euclidean_distance(rect1: &Rect, rect2: &Rect) -> f64 {
        let center1_x = rect1.x + rect1.width / 2.0;
        let center1_y = rect1.y + rect1.height / 2.0;
        let center2_x = rect2.x + rect2.width / 2.0;
        let center2_y = rect2.y + rect2.height / 2.0;

        let dx = center2_x - center1_x;
        let dy = center2_y - center1_y;
        (dx * dx + dy * dy).sqrt()
    }

    /// Calculate proximity score between child and parent
    /// Returns value between 0 and 1 (1 = very close, 0 = far)
    pub fn calculate_proximity_score(
        child_rect: &Rect,
        parent_rect: &Rect,
        tree_distance: usize,
    ) -> f64 {
        // Pixel distance component (normalized)
        let pixel_dist = Self::euclidean_distance(child_rect, parent_rect);
        let pixel_score = 1.0 / (1.0 + pixel_dist / 100.0);

        // Tree distance component
        let tree_score = 1.0 / (1.0 + tree_distance as f64);

        // Check if they share visual container (simplified: overlapping or very close)
        let container_score = if pixel_dist < 200.0 { 0.2 } else { 0.0 };

        // Weighted combination
        0.5 * pixel_score + 0.3 * tree_score + 0.2 * container_score
    }
}
```

**Step 4: Run test to verify it passes**

Run: `cd Zaplr/Rust && cargo test search_context_test --lib`
Expected: PASS (4 tests)

**Step 5: Commit**

```bash
cd /Users/rbaumier/www/zaplr
git add Zaplr/Rust/src/extractor/search_context.rs
git commit -m "feat: add proximity calculation methods to SearchContext"
```

---

## Task 3: Integrate Contextual Search with FuzzyMatcher

**Files:**
- Modify: `Zaplr/Rust/src/extractor/search_context.rs`

**Step 1: Write the failing test**

Add to tests section:

```rust
#[test]
fn test_contextual_search() {
    let ctx = SearchContext::new();

    // Mock candidates
    let candidates = vec!["zombies article", "comments", "other comments"];
    let rects = vec![
        Rect { x: 0.0, y: 0.0, width: 100.0, height: 20.0 },    // zombies
        Rect { x: 10.0, y: 30.0, width: 80.0, height: 20.0 },   // comments (close)
        Rect { x: 500.0, y: 500.0, width: 80.0, height: 20.0 }, // other comments (far)
    ];

    let results = ctx.search_contextual("zombies comments", &candidates, &rects, 0);

    // Should return comments sorted by proximity to zombies
    assert_eq!(results.len(), 2); // Both comments match
    assert_eq!(results[0].0, 1); // Index 1 (closer comments) should be first
}
```

**Step 2: Run test to verify it fails**

Run: `cd Zaplr/Rust && cargo test search_context_test::test_contextual_search --lib`
Expected: FAIL with "method search_contextual not found"

**Step 3: Implement contextual search**

Add to `SearchContext` impl:

```rust
use super::fuzzy_matcher;
use std::ffi::CString;

impl SearchContext {
    // ... existing methods ...

    /// Perform contextual search with parent-child relationships
    pub fn search_contextual(
        &self,
        query: &str,
        candidates: &[&str],
        rects: &[Rect],
        parent_focused_index: usize,
    ) -> Vec<(usize, f64)> {
        let segments = self.parse_query(query);

        if segments.len() == 1 {
            // Normal search - use fuzzy matcher directly
            return self.fuzzy_match_simple(segments[0], candidates);
        }

        // Contextual search
        let parent_query = segments[0];
        let child_query = segments[1];

        // First find parent matches
        let parent_matches = self.fuzzy_match_simple(parent_query, candidates);
        if parent_matches.is_empty() {
            return Vec::new();
        }

        // Get the focused parent element
        let parent_idx = if parent_focused_index < parent_matches.len() {
            parent_matches[parent_focused_index].0
        } else {
            parent_matches[0].0
        };

        let parent_rect = &rects[parent_idx];

        // Find child matches with proximity scoring
        let child_matches = self.fuzzy_match_simple(child_query, candidates);
        let mut results: Vec<(usize, f64)> = child_matches
            .into_iter()
            .filter(|(idx, _)| *idx != parent_idx) // Don't match parent itself
            .map(|(idx, text_score)| {
                let child_rect = &rects[idx];
                let proximity_score = Self::calculate_proximity_score(
                    child_rect,
                    parent_rect,
                    1, // Simplified: assume tree distance of 1
                );

                // Combine text score and proximity
                let combined_score = 0.4 * text_score + 0.6 * proximity_score;
                (idx, combined_score)
            })
            .collect();

        // Sort by combined score (descending)
        results.sort_by(|a, b| b.1.partial_cmp(&a.1).unwrap());
        results
    }

    /// Simple fuzzy matching wrapper (returns normalized scores 0-1)
    fn fuzzy_match_simple(&self, query: &str, candidates: &[&str]) -> Vec<(usize, f64)> {
        candidates
            .iter()
            .enumerate()
            .filter(|(_, candidate)| {
                candidate.to_lowercase().contains(&query.to_lowercase())
            })
            .map(|(idx, _)| (idx, 1.0))
            .collect()
    }
}
```

**Step 4: Run test to verify it passes**

Run: `cd Zaplr/Rust && cargo test search_context_test --lib`
Expected: PASS (5 tests)

**Step 5: Commit**

```bash
cd /Users/rbaumier/www/zaplr
git add Zaplr/Rust/src/extractor/search_context.rs
git commit -m "feat: implement contextual search with proximity scoring"
```

---

## Task 4: Create FFI Bridge for SearchContext

**Files:**
- Create: `Zaplr/Rust/src/ffi/search_context_ffi.rs`
- Modify: `Zaplr/Rust/src/ffi/mod.rs`
- Modify: `Zaplr/Rust/src/lib.rs`

**Step 1: Write the failing test**

This will be tested through Swift integration, so we create the FFI interface first.

**Step 2: Create FFI wrapper**

Create file `Zaplr/Rust/src/ffi/search_context_ffi.rs`:

```rust
use std::os::raw::{c_char, c_void};
use std::ffi::{CStr, CString};
use crate::extractor::search_context::SearchContext;
use crate::extractor::fuzzy_matcher::{Rect, MatchResult};

/// FFI result structure for contextual search
#[repr(C)]
pub struct ContextualSearchResult {
    pub matches: *mut MatchResult,
    pub matches_count: usize,
    pub parent_index: i32, // -1 if no parent
}

/// Perform contextual search with space-separated segments
#[no_mangle]
pub extern "C" fn search_with_context(
    query: *const c_char,
    candidates: *const *const c_char,
    candidates_len: usize,
    rects: *const Rect,
    rects_len: usize,
    focused_indices: *const usize,
    focused_indices_len: usize,
    results_out: *mut MatchResult,
    results_capacity: usize,
) -> usize {
    if query.is_null() || candidates.is_null() || results_out.is_null() {
        return 0;
    }

    // Convert C strings to Rust
    let query_str = unsafe {
        match CStr::from_ptr(query).to_str() {
            Ok(s) => s,
            Err(_) => return 0,
        }
    };

    let candidates_vec: Vec<&str> = unsafe {
        std::slice::from_raw_parts(candidates, candidates_len)
            .iter()
            .filter_map(|&ptr| {
                if ptr.is_null() {
                    None
                } else {
                    CStr::from_ptr(ptr).to_str().ok()
                }
            })
            .collect()
    };

    let rects_vec: Vec<Rect> = if !rects.is_null() && rects_len == candidates_len {
        unsafe { std::slice::from_raw_parts(rects, rects_len).to_vec() }
    } else {
        // Create dummy rects if not provided
        vec![Rect { x: 0.0, y: 0.0, width: 1.0, height: 1.0 }; candidates_len]
    };

    let focused_indices_vec: Vec<usize> = if !focused_indices.is_null() {
        unsafe { std::slice::from_raw_parts(focused_indices, focused_indices_len).to_vec() }
    } else {
        vec![0]
    };

    // Perform contextual search
    let ctx = SearchContext::new();
    let parent_idx = if focused_indices_vec.is_empty() { 0 } else { focused_indices_vec[0] };
    let results = ctx.search_contextual(query_str, &candidates_vec, &rects_vec, parent_idx);

    // Copy results to output buffer
    let count = results.len().min(results_capacity);
    unsafe {
        for (i, (idx, score)) in results.iter().take(count).enumerate() {
            let result = results_out.add(i);
            (*result).candidate_index = *idx as u32;
            (*result).score = (score * 1000.0) as i32; // Convert to integer score
        }
    }

    count
}

/// Free memory allocated by Rust (if needed in future)
#[no_mangle]
pub extern "C" fn free_contextual_results(_results: *mut ContextualSearchResult) {
    // Currently not needed as Swift manages the memory
}
```

**Step 3: Add to ffi/mod.rs**

Modify `Zaplr/Rust/src/ffi/mod.rs` to add:

```rust
pub mod search_context_ffi;
```

**Step 4: Export in lib.rs**

Modify `Zaplr/Rust/src/lib.rs` to add:

```rust
pub use ffi::search_context_ffi::*;
```

**Step 5: Build Rust library**

Run: `cd Zaplr/Rust && cargo build --release`
Expected: SUCCESS

**Step 6: Commit**

```bash
cd /Users/rbaumier/www/zaplr
git add Zaplr/Rust/src/ffi/search_context_ffi.rs Zaplr/Rust/src/ffi/mod.rs Zaplr/Rust/src/lib.rs
git commit -m "feat: add FFI bridge for contextual search"
```

---

## Task 5: Create Swift SearchContext Service

**Files:**
- Create: `Zaplr/Services/SearchContextService.swift`
- Modify: `Zaplr.xcodeproj/project.pbxproj` (via Xcode)

**Step 1: Create SearchContextService.swift**

Create file `Zaplr/Services/SearchContextService.swift`:

```swift
import Foundation
import AppKit

/// Service for managing contextual parent-child search
class SearchContextService {
    struct SearchSegment {
        let query: String
        let focusedIndex: Int
        let focusedElement: UIElement?
    }

    private var segments: [SearchSegment] = []
    private var allElements: [UIElement] = []

    /// Check if we're in contextual mode (has space in query)
    func isContextual(query: String) -> Bool {
        return query.contains(" ")
    }

    /// Parse query into segments
    func parseSegments(from query: String) -> [String] {
        return query.split(separator: " ").map(String.init)
    }

    /// Perform contextual search using Rust FFI
    func searchContextual(
        query: String,
        elements: [UIElement],
        focusedIndices: [Int]
    ) -> [UIElement] {
        self.allElements = elements

        // Convert strings to C strings
        let queryCString = query.cString(using: .utf8)!
        let candidateCStrings = elements.map { element in
            element.text?.cString(using: .utf8) ?? "".cString(using: .utf8)!
        }

        // Convert rects
        let rects = elements.map { element in
            Rect(
                x: element.frame.origin.x,
                y: element.frame.origin.y,
                width: element.frame.size.width,
                height: element.frame.size.height
            )
        }

        // Prepare results buffer
        var results = Array(repeating: MatchResult(candidate_index: 0, score: 0), count: elements.count)

        // Call Rust FFI
        let matchCount = queryCString.withUnsafeBufferPointer { queryPtr in
            candidateCStrings.withUnsafeBufferPointer { candidatesPtr in
                let candidatePtrs = candidatesPtr.map { $0.withUnsafeBufferPointer { $0.baseAddress } }

                return candidatePtrs.withUnsafeBufferPointer { ptrsPtr in
                    rects.withUnsafeBufferPointer { rectsPtr in
                        focusedIndices.withUnsafeBufferPointer { indicesPtr in
                            results.withUnsafeMutableBufferPointer { resultsPtr in
                                search_with_context(
                                    queryPtr.baseAddress,
                                    ptrsPtr.baseAddress,
                                    candidateCStrings.count,
                                    rectsPtr.baseAddress,
                                    rects.count,
                                    indicesPtr.baseAddress,
                                    focusedIndices.count,
                                    resultsPtr.baseAddress,
                                    results.count
                                )
                            }
                        }
                    }
                }
            }
        }

        // Convert results back to UIElements
        let matchedElements = (0..<matchCount).compactMap { i -> UIElement? in
            let index = Int(results[i].candidate_index)
            guard index < elements.count else { return nil }
            return elements[index]
        }

        return matchedElements
    }

    /// Get the current parent element (if in contextual mode)
    func getParentElement() -> UIElement? {
        guard segments.count > 0 else { return nil }
        return segments[segments.count - 1].focusedElement
    }

    /// Update segments based on current query and focused element
    func updateSegments(query: String, focusedElement: UIElement?, focusedIndex: Int) {
        let parts = parseSegments(from: query)

        // Rebuild segments array
        segments = parts.enumerated().map { (index, part) in
            SearchSegment(
                query: part,
                focusedIndex: index == parts.count - 1 ? focusedIndex : 0,
                focusedElement: index == parts.count - 1 ? focusedElement : nil
            )
        }
    }
}
```

**Step 2: Add to Xcode project**

Note to implementer: You need to manually add this file to the Xcode project:
1. Open Zaplr.xcodeproj in Xcode
2. Right-click on "Services" group
3. Select "Add Files to Zaplr..."
4. Select SearchContextService.swift
5. Ensure "Copy items if needed" is unchecked
6. Click "Add"

**Step 3: Build to verify**

Run: `xcodebuild -scheme Zaplr -configuration Debug build`
Expected: SUCCESS (or minor warnings)

**Step 4: Commit**

```bash
cd /Users/rbaumier/www/zaplr
git add Zaplr/Services/SearchContextService.swift
git commit -m "feat: add SearchContextService for managing contextual search"
```

---

## Task 6: Update SearchView for Contextual Mode

**Files:**
- Modify: `Zaplr/UI/SearchView.swift`
- Modify: `Zaplr/UI/OverlayWindow.swift`

**Step 1: Modify SearchView to detect contextual mode**

In `Zaplr/UI/SearchView.swift`, find the `SearchView` struct and add after line 42:

```swift
// Add new property for context service
@StateObject private var contextService = SearchContextService()
```

**Step 2: Add contextual search handling**

In the same file, find the `onSearchTextChange` callback (around line 83) and replace with:

```swift
onSearchTextChange: {
    // Check if we entered contextual mode
    if contextService.isContextual(query: searchQuery) {
        // Update context service with current state
        let focusedElement = selectedIndex < results.count ?
            results[selectedIndex].element : nil
        contextService.updateSegments(
            query: searchQuery,
            focusedElement: focusedElement,
            focusedIndex: selectedIndex
        )
    }
    onSearchTextChange?()
}
```

**Step 3: Add parent highlight indicator**

After the FilterModeTag view (around line 53), add:

```swift
// Show parent indicator in contextual mode
if contextService.isContextual(query: searchQuery),
   let parent = contextService.getParentElement() {
    Text("↳")
        .font(.system(size: 12))
        .foregroundColor(.red)
        .padding(.horizontal, 4)
}
```

**Step 4: Update OverlayWindow for parent-child rendering**

In `Zaplr/UI/OverlayWindow.swift`, find the class definition and add:

```swift
private var parentElement: UIElement?
private var childElements: [UIElement] = []
private var isContextualMode = false

/// Set contextual mode with parent and children
func setContextualMode(parent: UIElement?, children: [UIElement]) {
    self.parentElement = parent
    self.childElements = children
    self.isContextualMode = true
    needsDisplay = true
}
```

**Step 5: Add arrow drawing for parent-child relationship**

In the drawing code of OverlayWindow, add rendering for parent-child arrow:

```swift
// In the draw method, after existing element rendering
if isContextualMode, let parent = parentElement, !childElements.isEmpty {
    // Draw parent in red
    NSColor.red.withAlphaComponent(0.3).setFill()
    let parentRect = NSRect(
        x: parent.frame.origin.x,
        y: parent.frame.origin.y,
        width: parent.frame.size.width,
        height: parent.frame.size.height
    )
    parentRect.fill()

    // Draw arrow to focused child
    if let focusedChild = childElements.first {
        NSColor.red.setStroke()
        let path = NSBezierPath()

        // Calculate arrow from parent center to child center
        let parentCenter = NSPoint(
            x: parentRect.midX,
            y: parentRect.midY
        )
        let childCenter = NSPoint(
            x: focusedChild.frame.midX,
            y: focusedChild.frame.midY
        )

        path.move(to: parentCenter)
        path.line(to: childCenter)
        path.lineWidth = 2.0
        path.stroke()

        // Draw arrowhead
        DrawingUtils.drawArrowhead(at: childCenter, angle: atan2(
            childCenter.y - parentCenter.y,
            childCenter.x - parentCenter.x
        ))
    }

    // Draw children in green
    NSColor.green.withAlphaComponent(0.3).setFill()
    for child in childElements {
        let childRect = NSRect(
            x: child.frame.origin.x,
            y: child.frame.origin.y,
            width: child.frame.size.width,
            height: child.frame.size.height
        )
        childRect.fill()
    }
}
```

**Step 6: Commit**

```bash
cd /Users/rbaumier/www/zaplr
git add Zaplr/UI/SearchView.swift Zaplr/UI/OverlayWindow.swift
git commit -m "feat: update UI for contextual search mode"
```

---

## Task 7: Integrate with ElementSearchService

**Files:**
- Modify: `Zaplr/Services/ElementSearchService.swift`

**Step 1: Add contextual search method**

In `ElementSearchService.swift`, add after line 50:

```swift
private let contextService = SearchContextService()

/// Perform contextual search with parent-child relationships
func searchWithContext(
    query: String,
    filterMode: FilterMode = .all,
    focusedIndices: [Int] = [0]
) -> [UIElement] {
    // Use cached elements
    let elements = filterMode == .all ? cachedElementsAll : cachedElementsInput

    if contextService.isContextual(query: query) {
        // Contextual search via Rust
        return contextService.searchContextual(
            query: query,
            elements: elements,
            focusedIndices: focusedIndices
        )
    } else {
        // Normal fuzzy search
        return performFuzzySearch(query: query, elements: elements)
    }
}

/// Get current parent element in contextual mode
func getContextualParent(for query: String) -> UIElement? {
    guard contextService.isContextual(query: query) else { return nil }
    return contextService.getParentElement()
}
```

**Step 2: Update existing search method to use context**

Find the `search` method and modify to call `searchWithContext` when appropriate:

```swift
func search(query: String, filterMode: FilterMode = .all) -> [SearchResult] {
    let focusedIndex = shortcutStartIndex
    let elements = searchWithContext(
        query: query,
        filterMode: filterMode,
        focusedIndices: [focusedIndex]
    )

    return elements.enumerated().map { index, element in
        SearchResult(
            element: element,
            score: Float(elements.count - index), // Simple scoring based on order
            shortcutKey: index < 9 ? "\(index + 1)" : nil
        )
    }
}
```

**Step 3: Commit**

```bash
cd /Users/rbaumier/www/zaplr
git add Zaplr/Services/ElementSearchService.swift
git commit -m "feat: integrate contextual search with ElementSearchService"
```

---

## Task 8: Add Keyboard Shortcuts for Contextual Mode

**Files:**
- Modify: `Zaplr/Core/KeyboardEventManager.swift`

**Step 1: Add Cmd+1-5 handling in contextual mode**

In `KeyboardEventManager.swift`, find the number key handling section and add:

```swift
// Check if we're in contextual mode
if searchService.isContextualMode(query: currentQuery) {
    // In contextual mode, Cmd+Number selects children
    if modifiers.contains(.command) && keyCode >= kVK_ANSI_1 && keyCode <= kVK_ANSI_5 {
        let index = Int(keyCode - kVK_ANSI_1)
        if let childElement = searchService.getContextualChild(at: index) {
            // Select the child element
            selectElement(childElement)
            return true
        }
    }
}
```

**Step 2: Add space key handling for mode transition**

Add handling for space key to lock parent:

```swift
// Space key handling for contextual mode
if keyCode == kVK_Space && !currentQuery.isEmpty {
    // Space triggers contextual mode - lock current element as parent
    if let currentElement = getCurrentFocusedElement() {
        searchService.lockAsParent(element: currentElement)
        // Add space to query to indicate contextual mode
        currentQuery += " "
        updateSearchDisplay()
        return true
    }
}
```

**Step 3: Add backspace handling for mode exit**

```swift
// Backspace on empty child query exits contextual mode
if keyCode == kVK_Delete && searchService.isContextualMode(query: currentQuery) {
    let segments = currentQuery.split(separator: " ")
    if segments.count >= 2 && segments.last?.isEmpty == true {
        // Remove the trailing space to exit contextual mode
        currentQuery = String(segments.dropLast().joined(separator: " "))
        searchService.exitContextualMode()
        updateSearchDisplay()
        return true
    }
}
```

**Step 4: Commit**

```bash
cd /Users/rbaumier/www/zaplr
git add Zaplr/Core/KeyboardEventManager.swift
git commit -m "feat: add keyboard shortcuts for contextual search mode"
```

---

## Task 9: Create Integration Tests

**Files:**
- Create: `Tests/ContextualSearchTests.swift`

**Step 1: Create test file**

Create file `Tests/ContextualSearchTests.swift`:

```swift
import XCTest
@testable import Zaplr

class ContextualSearchTests: XCTestCase {
    var searchService: ElementSearchService!
    var contextService: SearchContextService!

    override func setUp() {
        super.setUp()
        let coordinator = ExtractionCoordinator()
        searchService = ElementSearchService(coordinator: coordinator)
        contextService = SearchContextService()
    }

    func testParsesSingleSegment() {
        let segments = contextService.parseSegments(from: "zombies")
        XCTAssertEqual(segments.count, 1)
        XCTAssertEqual(segments[0], "zombies")
    }

    func testParsesMultipleSegments() {
        let segments = contextService.parseSegments(from: "zombies comments reply")
        XCTAssertEqual(segments.count, 3)
        XCTAssertEqual(segments[0], "zombies")
        XCTAssertEqual(segments[1], "comments")
        XCTAssertEqual(segments[2], "reply")
    }

    func testContextualModeDetection() {
        XCTAssertFalse(contextService.isContextual(query: "zombies"))
        XCTAssertTrue(contextService.isContextual(query: "zombies comments"))
        XCTAssertTrue(contextService.isContextual(query: "zombies comments reply"))
    }

    func testProximityScoring() {
        // Create mock elements
        let parentElement = UIElement(
            text: "Zombie Article",
            frame: CGRect(x: 100, y: 100, width: 200, height: 50)
        )

        let nearChild = UIElement(
            text: "42 comments",
            frame: CGRect(x: 110, y: 160, width: 100, height: 30)
        )

        let farChild = UIElement(
            text: "99 comments",
            frame: CGRect(x: 500, y: 500, width: 100, height: 30)
        )

        let elements = [parentElement, nearChild, farChild]

        // Search should rank near child higher
        let results = contextService.searchContextual(
            query: "zombie comments",
            elements: elements,
            focusedIndices: [0]
        )

        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results[0].text, "42 comments") // Near child first
        XCTAssertEqual(results[1].text, "99 comments") // Far child second
    }
}
```

**Step 2: Run tests**

Run: `xcodebuild test -scheme Zaplr -destination 'platform=macOS'`
Expected: PASS

**Step 3: Commit**

```bash
cd /Users/rbaumier/www/zaplr
git add Tests/ContextualSearchTests.swift
git commit -m "test: add integration tests for contextual search"
```

---

## Task 10: Build and Manual Testing

**Files:**
- No file changes, just build and test

**Step 1: Full rebuild**

Run: `./build.sh`
Expected: Build completes successfully, app launches

**Step 2: Manual test checklist**

Test the following scenarios:
1. Type "zombies" → normal search works
2. Type "zombies " (with space) → locks "zombies" element as parent
3. Continue typing "comments" → shows comments near zombies
4. Press Cmd+1 → selects first child comment
5. Press Cmd+2 → selects second child comment
6. Backspace to remove "comments" → stays in contextual mode
7. Backspace to remove space → exits contextual mode
8. Type "list zombies comments" → three-level hierarchy works

**Step 3: Fix any issues found**

If tests fail, debug and fix issues before proceeding.

**Step 4: Final commit**

```bash
cd /Users/rbaumier/www/zaplr
git add -A
git commit -m "feat: complete contextual parent-child search implementation"
```

---

## Completion Checklist

- [ ] SearchContext Rust module created and tested
- [ ] Proximity calculation implemented
- [ ] FFI bridge established
- [ ] Swift SearchContextService integrated
- [ ] UI updated with contextual indicators
- [ ] Keyboard shortcuts (Cmd+1-5, space, backspace) working
- [ ] Parent shown in red, children in green
- [ ] Arrow drawn from parent to focused child
- [ ] Integration tests passing
- [ ] Manual testing completed
- [ ] All code committed

## Notes for Implementer

1. **Build Order**: Always build Rust first (`cargo build --release`), then Swift
2. **FFI Safety**: All FFI calls use pre-allocated buffers from Swift side
3. **Performance**: Proximity calculations happen in Rust for speed
4. **UI Updates**: Parent/child highlights use existing overlay system
5. **Testing**: Run Rust tests with `cargo test`, Swift tests with `xcodebuild test`

## Architecture Summary

```
User Input → SearchView → ElementSearchService → SearchContextService
                ↓                                         ↓
            UI Updates                              Rust FFI (search_with_context)
                ↓                                         ↓
          OverlayWindow                            SearchContext (Rust)
         (red/green/arrow)                        (proximity scoring)
```

The system maintains backward compatibility - searches without spaces work exactly as before.