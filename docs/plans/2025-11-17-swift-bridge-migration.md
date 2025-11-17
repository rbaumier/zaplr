# Swift-Bridge Migration Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Replace manual unsafe FFI with swift-bridge auto-generated bindings to eliminate pointer lifetime bugs

**Architecture:** Use swift-bridge crate to auto-generate safe FFI glue code between Swift and Rust. Declare custom structs (ContextRect, ContextMatchResult) in the bridge module so they can be used with Vec<T>.

**Tech Stack:**
- swift-bridge 0.1 (Rust crate for auto-generating FFI)
- swift-bridge-build 0.1 (build-time code generator)
- Xcode bridging header for C/Swift interop

---

## Task 1: Add swift-bridge Dependencies

**Files:**
- Modify: `Zaplr/Rust/Cargo.toml`

**Step 1: Add swift-bridge to dependencies**

Add to `Cargo.toml`:

```toml
[dependencies]
cocoa-foundation = "0.1"
core-foundation = "0.9"
core-graphics = "0.23"
libc = "0.2"
objc2 = "0.5"
objc2-foundation = "0.2"
fuzzy-matcher = "0.3"
strsim = "0.11"
unicode-normalization = "0.1"
swift-bridge = "0.1"

[build-dependencies]
swift-bridge-build = "0.1"
```

**Step 2: Verify dependencies compile**

Run: `cd Zaplr/Rust && cargo check`
Expected: "Finished dev [unoptimized + debuginfo] target(s)"

**Step 3: Commit**

```bash
git add Zaplr/Rust/Cargo.toml Zaplr/Rust/Cargo.lock
git commit -m "deps: add swift-bridge for safe FFI generation"
```

---

## Task 2: Create Build Script

**Files:**
- Create: `Zaplr/Rust/build.rs`

**Step 1: Write build script**

Create `Zaplr/Rust/build.rs`:

```rust
fn main() {
    let bridge_files = vec!["src/bridge/mod.rs"];

    for file in &bridge_files {
        println!("cargo:rerun-if-changed={}", file);
    }

    swift_bridge_build::parse_bridges(bridge_files)
        .write_all_concatenated("../Generated/", env!("CARGO_PKG_NAME"));
}
```

**Step 2: Verify build script syntax**

Run: `cd Zaplr/Rust && cargo check`
Expected: Error "can't find crate for `bridge`" (normal - we haven't created it yet)

**Step 3: Commit**

```bash
git add Zaplr/Rust/build.rs
git commit -m "build: add swift-bridge code generation script"
```

---

## Task 3: Create Bridge Module

**Files:**
- Create: `Zaplr/Rust/src/bridge/mod.rs`
- Modify: `Zaplr/Rust/src/lib.rs`

**Step 1: Create bridge module directory**

Run: `mkdir -p Zaplr/Rust/src/bridge`

**Step 2: Write bridge module**

Create `Zaplr/Rust/src/bridge/mod.rs`:

```rust
use crate::extractor::search_context::SearchContext;
use crate::extractor::fuzzy_matcher::Rect;

#[swift_bridge::bridge]
mod ffi {
    // Declare custom structs in bridge so they can be used with Vec<T>
    #[swift_bridge(swift_repr = "struct")]
    pub struct ContextRect {
        pub x: f64,
        pub y: f64,
        pub width: f64,
        pub height: f64,
    }

    #[swift_bridge(swift_repr = "struct")]
    pub struct ContextMatchResult {
        pub candidate_index: u32,
        pub score: i32,
    }

    extern "Rust" {
        fn search_with_context_bridge(
            query: String,
            candidates: Vec<String>,
            rects: Vec<ContextRect>,
            focused_index: usize,
        ) -> Vec<ContextMatchResult>;
    }
}

pub fn search_with_context_bridge(
    query: String,
    candidates: Vec<String>,
    rects: Vec<ffi::ContextRect>,
    focused_index: usize,
) -> Vec<ffi::ContextMatchResult> {
    eprintln!("🦀 Rust: search_with_context_bridge called");
    eprintln!("🦀 Query: '{}' (length={})", query, query.len());
    eprintln!("🦀 Candidates: {} items", candidates.len());
    eprintln!("🦀 Rects: {} items", rects.len());
    eprintln!("🦀 Focused index: {}", focused_index);

    // Convert ContextRect to internal Rect
    let rust_rects: Vec<Rect> = rects
        .iter()
        .map(|r| Rect {
            x: r.x,
            y: r.y,
            width: r.width,
            height: r.height,
        })
        .collect();

    // Convert Vec<String> to Vec<&str>
    let candidates_refs: Vec<&str> = candidates.iter().map(|s| s.as_str()).collect();

    // Perform contextual search
    let ctx = SearchContext::new();
    let results = ctx.search_contextual(&query, &candidates_refs, &rust_rects, focused_index);

    eprintln!("🦀 Rust: Found {} results", results.len());

    // Convert to ContextMatchResult
    results
        .iter()
        .map(|(idx, score)| ffi::ContextMatchResult {
            candidate_index: *idx as u32,
            score: (score * 1000.0) as i32,
        })
        .collect()
}
```

**Step 3: Export bridge module in lib.rs**

Add to `Zaplr/Rust/src/lib.rs`:

```rust
pub mod bridge;
pub use bridge::*;
```

**Step 4: Build Rust and generate Swift code**

Run: `cd Zaplr/Rust && cargo build --release`
Expected: Success + generated files in `Zaplr/Generated/`

**Step 5: Verify generated files exist**

Run: `ls -la Zaplr/Generated/`
Expected: See `SwiftBridgeCore.h`, `SwiftBridgeCore.swift`, `zaplr/zaplr.h`, `zaplr/zaplr.swift`

**Step 6: Commit**

```bash
git add Zaplr/Rust/src/bridge/ Zaplr/Rust/src/lib.rs Zaplr/Generated/
git commit -m "feat: add swift-bridge FFI module"
```

---

## Task 4: Create Bridging Header

**Files:**
- Create: `Zaplr/BridgingHeader.h`

**Step 1: Create bridging header**

Create `Zaplr/BridgingHeader.h`:

```c
//
//  BridgingHeader.h
//  Zaplr
//
//  Swift-Rust bridge header
//

#ifndef BridgingHeader_h
#define BridgingHeader_h

#include "Generated/SwiftBridgeCore.h"
#include "Generated/zaplr/zaplr.h"

#endif /* BridgingHeader_h */
```

**Step 2: Commit**

```bash
git add Zaplr/BridgingHeader.h
git commit -m "feat: add Objective-C bridging header"
```

---

## Task 5: Configure Xcode Project

**Files:**
- Modify: `Zaplr.xcodeproj/project.pbxproj` (via Xcode GUI)
- Add: `Zaplr/Generated/SwiftBridgeCore.swift`
- Add: `Zaplr/Generated/zaplr/zaplr.swift`

**Step 1: Add Generated files to Xcode**

Manual steps in Xcode:
1. Open `Zaplr.xcodeproj` in Xcode
2. Right-click on project navigator → Add Files to "Zaplr"
3. Select `Zaplr/Generated/` folder
4. Ensure "Create folder references" is selected
5. Click Add

**Step 2: Set bridging header path**

In Xcode:
1. Select project → Target "Zaplr" → Build Settings
2. Search for "Bridging Header"
3. Set `SWIFT_OBJC_BRIDGING_HEADER` to: `$(PROJECT_DIR)/Zaplr/BridgingHeader.h`

**Step 3: Verify Xcode project compiles**

Run: `xcodebuild -scheme Zaplr -configuration Release clean build`
Expected: BUILD SUCCEEDED (may have warnings)

**Step 4: Commit**

```bash
git add Zaplr.xcodeproj/project.pbxproj
git commit -m "config: add Generated files and bridging header to Xcode"
```

---

## Task 6: Update Swift Code

**Files:**
- Modify: `Zaplr/Services/ElementSearchService.swift:142-195`

**Step 1: Replace searchContextual method**

In `ElementSearchService.swift`, replace the `searchContextual` method (lines 142-195):

```swift
/// Perform contextual search using swift-bridge
private func searchContextual(
    query: String,
    elements: [UIElement],
    focusedIndices: [Int]
) -> [UIElement] {
    debugLog("🔍 Swift: Contextual search via swift-bridge with query='\(query)'")

    // Convert elements to candidates (RustVec<RustString>)
    var candidatesVec = RustVec<RustString>()
    for element in elements {
        candidatesVec.push(value: RustString(element.title))
    }

    // Convert element frames to rects (RustVec<ContextRect>)
    var rectsVec = RustVec<ContextRect>()
    for element in elements {
        rectsVec.push(value: ContextRect(
            x: element.frame.origin.x,
            y: element.frame.origin.y,
            width: element.frame.size.width,
            height: element.frame.size.height
        ))
    }

    let focusedIndex = focusedIndices.first ?? 0

    // Call Rust via swift-bridge (automatic memory management!)
    let results = search_with_context_bridge(
        RustString(query),
        candidatesVec,
        rectsVec,
        UInt(focusedIndex)
    )

    // Convert results back to UIElements
    var matchedElements: [UIElement] = []
    for i in 0..<results.len() {
        if let result = results.get(index: UInt(i)) {
            let idx = Int(result.candidate_index)
            if idx < elements.count {
                matchedElements.append(elements[idx])
            }
        }
    }

    debugLog("🔍 Swift: Found \(matchedElements.count) matches via swift-bridge")
    return matchedElements
}
```

**Step 2: Build Swift code**

Run: `xcodebuild -scheme Zaplr -configuration Release build`
Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Zaplr/Services/ElementSearchService.swift
git commit -m "refactor: migrate ElementSearchService to swift-bridge"
```

---

## Task 7: Integration Test

**Files:**
- None (manual testing)

**Step 1: Build and deploy**

Run: `./build.sh`
Expected: "✅ Build complete! - Zaplr is running"

**Step 2: Test contextual search**

Manual test:
1. Open Safari
2. Navigate to https://news.ycombinator.com
3. Press Cmd+Shift+Space (Zaplr hotkey)
4. Type "cdp comment" (contextual search with space)
5. Verify results appear

**Step 3: Check Rust logs for full query**

Run: `tail -50 /tmp/zaplr-events.jsonl | grep "cdp comment"`
Expected: See entries with full query "cdp comment" (not truncated to "cdp ")

**Step 4: Verify in production**

If working correctly:
- Query "cdp comment" should find elements matching both "cdp" and "comment" spatially
- No truncation at space character
- Rust logs show: "🦀 Query: 'cdp comment' (length=11)"

---

## Task 8: Cleanup Old FFI Code (Optional)

**Files:**
- Remove: `Zaplr/Rust/src/ffi/search_context_ffi.rs` (old manual FFI)
- Modify: `Zaplr/Rust/src/ffi/mod.rs`

**Step 1: Remove old FFI file**

Run: `git rm Zaplr/Rust/src/ffi/search_context_ffi.rs`

**Step 2: Update ffi/mod.rs**

Remove the line:
```rust
pub mod search_context_ffi;
```

**Step 3: Verify build still works**

Run: `cd Zaplr/Rust && cargo build --release`
Expected: Success

**Step 4: Commit**

```bash
git add Zaplr/Rust/src/ffi/
git commit -m "cleanup: remove old manual FFI code"
```

---

## Verification Checklist

- [ ] swift-bridge dependencies added
- [ ] build.rs generates code to Generated/
- [ ] Bridge module compiles in Rust
- [ ] Generated Swift files added to Xcode
- [ ] Bridging header configured
- [ ] ElementSearchService uses RustVec/RustString
- [ ] App builds successfully
- [ ] Contextual search "cdp comment" works without truncation
- [ ] Rust logs show full query string
- [ ] Old FFI code removed (optional)

## Notes for Engineer

**How to use custom structs with Vec<T>?**
Declare the struct inside `#[swift_bridge::bridge]` with `#[swift_bridge(swift_repr = "struct")]`. Then Vec<CustomStruct> works automatically - swift-bridge generates the Vectorizable conformance.

**Why eprintln! in Rust?**
For debugging. stderr goes to system log, viewable via Console.app or `log show`.

**What if build fails with "Module 'zaplr' not found"?**
1. Clean build: `cd Zaplr/Rust && cargo clean && cargo build`
2. Verify Generated/ files exist
3. Ensure Xcode has Generated/ folder with "Create folder references"
4. Clean Xcode: `rm -rf build/` then rebuild

**Testing strategy:**
1. Unit test: Direct Rust function calls (already done in search_context.rs)
2. Integration test: Real app usage with Safari/HN
3. Regression test: Verify "cdp comment" finds correct elements

## Success Criteria

✅ Build succeeds without errors
✅ "cdp comment" query works in Safari
✅ Rust logs show full "cdp comment" (not "cdp ")
✅ No pointer lifetime bugs
✅ Memory managed automatically by swift-bridge
