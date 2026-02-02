# DHH Code Review Fixes Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Address all critical issues and improvements identified in the DHH-style code review to improve code elegance, DRY compliance, and maintainability.

**Architecture:** Consolidate logging to a single mechanism, remove redundant comments, simplify the filter strategy pattern, and refactor repetitive hotkey handling.

**Tech Stack:** Swift 5, Rust, swift-bridge FFI

---

## Phase 1: Consolidate Logging (Critical)

### Task 1: Remove duplicate file logging in AccessibilityExtractor

**Files:**
- Modify: `Zaplr/Core/AccessibilityExtractor.swift:486-509`

**Step 1: Identify all manual file logging**

Search for direct `FileHandle` and `FileManager` usage for logging:
```bash
grep -n "FileHandle\|FileManager.*debug" Zaplr/Core/AccessibilityExtractor.swift
```

**Step 2: Replace manual file logging with debugLog()**

Replace this pattern (lines 486-509):
```swift
// DELETE THIS:
let countLogMessage = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))] 📊 Extracted \(rawElements.count) raw elements -> \(elements.count) after deduplication\n"
if let data = countLogMessage.data(using: .utf8) {
    if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
        if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
            fileHandle.seekToEndOfFile()
            fileHandle.write(data)
            fileHandle.closeFile()
        }
    }
}
```

With:
```swift
// ADD THIS:
debugLog("📊 Extracted \(rawElements.count) raw elements -> \(elements.count) after deduplication")
```

**Step 3: Remove second manual file logging block (lines 498-509)**

Replace:
```swift
// DELETE THIS:
for (index, element) in elements.prefix(10).enumerated() {
    let elementLogMessage = "[\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))]   Element \(index + 1): \(element.title) (role: \(element.role))\n"
    if let data = elementLogMessage.data(using: .utf8) {
        if FileManager.default.fileExists(atPath: "/tmp/zaplr-debug.log") {
            if let fileHandle = FileHandle(forWritingAtPath: "/tmp/zaplr-debug.log") {
                fileHandle.seekToEndOfFile()
                fileHandle.write(data)
                fileHandle.closeFile()
            }
        }
    }
}
```

With:
```swift
// ADD THIS:
for (index, element) in elements.prefix(10).enumerated() {
    debugLog("  Element \(index + 1): \(element.title) (role: \(element.role))")
}
```

**Step 4: Build to verify no regressions**

Run: `./build.sh`
Expected: Build succeeds with no errors

**Step 5: Commit**

```bash
git add Zaplr/Core/AccessibilityExtractor.swift
git commit -m "refactor: consolidate logging to debugLog() in AccessibilityExtractor"
```

---

### Task 2: Standardize Rust logging

**Files:**
- Modify: `Zaplr/Rust/src/extractor/search_context.rs:7-15`
- Modify: `Zaplr/Rust/src/state/mod.rs:4-16`
- Modify: `Zaplr/Rust/src/extractor/label_placement.rs:76-86`

**Step 1: Create shared logging macro in common module**

Create: `Zaplr/Rust/src/common/logging.rs`

```rust
use std::fs::OpenOptions;
use std::io::Write;

const LOG_PATH: &str = "/tmp/zaplr-rust-debug.log";

/// Centralized logging for all Rust modules
pub fn rust_log(msg: &str) {
    if let Ok(mut file) = OpenOptions::new()
        .create(true)
        .append(true)
        .open(LOG_PATH)
    {
        let timestamp = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map(|d| d.as_secs())
            .unwrap_or(0);
        let _ = writeln!(file, "[{}] {}", timestamp, msg);
    }
}

/// Macro for convenient logging with format strings
#[macro_export]
macro_rules! rust_log {
    ($($arg:tt)*) => {
        $crate::common::logging::rust_log(&format!($($arg)*))
    };
}
```

**Step 2: Export from common/mod.rs**

Modify: `Zaplr/Rust/src/common/mod.rs`

```rust
pub mod geometry;
pub mod logging;

pub use geometry::*;
pub use logging::rust_log;
```

**Step 3: Remove local rust_log functions**

In `search_context.rs`, delete lines 7-15:
```rust
// DELETE THIS:
fn rust_log(msg: &str) {
    if let Ok(mut file) = OpenOptions::new()
        .create(true)
        .append(true)
        .open("/tmp/zaplr-rust-debug.log")
    {
        let _ = writeln!(file, "{}", msg);
    }
}
```

Replace with:
```rust
use crate::common::rust_log;
```

In `state/mod.rs`, delete lines 4-16:
```rust
// DELETE THIS:
fn rust_log(msg: &str) {
    if let Ok(mut file) = OpenOptions::new()
        .create(true)
        .append(true)
        .open("/tmp/zaplr-rust-debug.log")
    {
        let timestamp = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_secs();
        let _ = writeln!(file, "[{}] {}", timestamp, msg);
    }
}
```

Replace with:
```rust
use crate::common::rust_log;
```

In `label_placement.rs`, delete lines 76-86:
```rust
// DELETE THIS:
fn log_to_file(msg: &str) {
    let log_path = "/tmp/zaplr-label-placement.log";
    if let Ok(mut file) = OpenOptions::new()
        .create(true)
        .append(true)
        .open(log_path)
    {
        let _ = writeln!(file, "{}", msg);
    }
}
```

Replace with:
```rust
use crate::common::rust_log;
```

And rename all `log_to_file(` calls to `rust_log(`.

**Step 4: Run Rust tests**

Run: `cd Zaplr/Rust && cargo test`
Expected: All tests pass

**Step 5: Commit**

```bash
git add Zaplr/Rust/src/
git commit -m "refactor: centralize Rust logging to common::rust_log"
```

---

## Phase 2: Remove Narrating Comments

### Task 3: Clean up obvious comments in Swift

**Files:**
- Modify: `Zaplr/Core/UIElement.swift`
- Modify: `Zaplr/Core/ElementFilter.swift`
- Modify: `Zaplr/Core/AccessibilityExtractor.swift`

**Step 1: Remove "Get children array" type comments in UIElement.swift**

Lines 163-165, 225-227, 255-257 - delete comments like:
```swift
// DELETE: "// Get children array"
// DELETE: "// Check first child's role"
// DELETE: "// Get heading's title"
```

The code is self-documenting.

**Step 2: Remove step comments in label_placement.rs**

Lines 394-398, 401, 418 - delete:
```rust
// DELETE: "// Step 1: Validate"
// DELETE: "// Step 2: Sort"
// DELETE: "// Step 3: Initialize spatial grids"
// DELETE: "// Step 4: Greedy placement"
```

**Step 3: Build to verify**

Run: `./build.sh`
Expected: Build succeeds

**Step 4: Commit**

```bash
git add Zaplr/Core/UIElement.swift Zaplr/Core/ElementFilter.swift Zaplr/Rust/src/extractor/label_placement.rs
git commit -m "refactor: remove narrating comments that duplicate method names"
```

---

## Phase 3: Simplify HotkeyManager Callbacks

### Task 4: Refactor hotkey dispatch logic

**Files:**
- Modify: `Zaplr/Core/HotkeyManager.swift:102-128`

**Step 1: Replace if-else chain with switch**

Replace lines 102-128:
```swift
// DELETE THIS:
if hotkeyID.id == 1 {
    let capturedApp = NSWorkspace.shared.frontmostApplication
    DispatchQueue.main.async {
        manager.onHotkeyPressed?(capturedApp)
    }
} else if hotkeyID.id == 2 {
    DispatchQueue.main.async {
        manager.onRefreshPressed?()
    }
} else if hotkeyID.id == 3 {
    DispatchQueue.main.async {
        manager.onPreferencesPressed?()
    }
} else if hotkeyID.id == 4 {
    let capturedApp = NSWorkspace.shared.frontmostApplication
    DispatchQueue.main.async {
        manager.onInputFilterPressed?(capturedApp)
    }
}
```

With:
```swift
// ADD THIS:
let needsApp = hotkeyID.id == 1 || hotkeyID.id == 4
let capturedApp = needsApp ? NSWorkspace.shared.frontmostApplication : nil

DispatchQueue.main.async {
    switch hotkeyID.id {
    case 1:
        manager.onHotkeyPressed?(capturedApp)
    case 2:
        manager.onRefreshPressed?()
    case 3:
        manager.onPreferencesPressed?()
    case 4:
        manager.onInputFilterPressed?(capturedApp)
    default:
        debugLog("⚠️ Unknown hotkey ID: \(hotkeyID.id)")
    }
}
```

**Step 2: Build and test hotkeys manually**

Run: `./build.sh`
Then test: Option+Z, Cmd+R, Cmd+comma hotkeys still work

**Step 3: Commit**

```bash
git add Zaplr/Core/HotkeyManager.swift
git commit -m "refactor: simplify hotkey dispatch with switch statement"
```

---

## Phase 4: Clean Up FFI Workaround Comments

### Task 5: Remove or update stale TODO comments in bridge

**Files:**
- Modify: `Zaplr/Rust/src/bridge/mod.rs:58-80`

**Step 1: Decide on approach**

The swift-bridge workaround comments suggest upgrading to 0.2+. Check current version:
```bash
grep swift-bridge Zaplr/Rust/Cargo.toml
```

**Step 2: If not upgrading, accept the API and clean comments**

Replace verbose TODO block:
```rust
// DELETE THIS:
// Original function - requires Vectorizable conformance (not available in swift-bridge 0.1)
// fn search_with_context_bridge(
//     query: String,
//     candidates: Vec<String>,
//     rects: Vec<ContextRect>,
//     focused_index: usize,
// ) -> Vec<ContextMatchResult>;

// WORKAROUND: Flatten both inputs and outputs to primitive types
// swift-bridge 0.1 doesn't support Vec<CustomStruct> because it requires
// Vectorizable conformance which is only available in newer versions.
// TODO: When upgrading to swift-bridge 0.2+, restore the original function
// signature above and remove this flattened version.
```

With concise comment:
```rust
// Flattened API due to swift-bridge 0.1 Vec<CustomStruct> limitation
fn search_with_context_bridge(
    // ...
```

**Step 3: Run cargo test**

Run: `cd Zaplr/Rust && cargo test`
Expected: All tests pass

**Step 4: Commit**

```bash
git add Zaplr/Rust/src/bridge/mod.rs
git commit -m "docs: simplify FFI bridge comments, accept flattened API"
```

---

## Phase 5: Simplify Filter Strategy (Optional - Lower Priority)

### Task 6: Evaluate filter strategy simplification

**Files:**
- Modify: `Zaplr/Core/ElementFilter.swift`

**Step 1: Count actual strategies**

```bash
grep -c "class.*FilterStrategy" Zaplr/Core/ElementFilter.swift
```

If only 3 strategies exist (Finder, Browser, Google), consider simplifying.

**Step 2: Decision checkpoint**

If the strategy pattern is being actively extended (check git log for new strategies), keep it.
If static for 6+ months, simplify to switch statement.

**Step 3: If simplifying, replace with direct approach**

This is optional and should be discussed with the team first. The current implementation works correctly - this is a taste decision.

**Step 4: Commit (if changes made)**

```bash
git add Zaplr/Core/ElementFilter.swift
git commit -m "refactor: simplify ElementFilter from strategy pattern to switch"
```

---

## Phase 6: Extract Scoring Functions in fuzzy_matcher.rs (Optional)

### Task 7: Split calculate_hybrid_score into composable functions

**Files:**
- Modify: `Zaplr/Rust/src/extractor/fuzzy_matcher.rs:24-146`

**Step 1: Extract skim_score function**

```rust
fn skim_score(skim: &SkimMatcherV2, query: &str, candidate: &str) -> i64 {
    skim.fuzzy_match(candidate, query).unwrap_or(0)
}
```

**Step 2: Extract word_concatenation_bonus function**

```rust
fn word_concatenation_bonus(query: &str, candidate: &str) -> i64 {
    // Lines 46-86 from calculate_hybrid_score
    // ...
}
```

**Step 3: Extract word_boundary_bonus function**

```rust
fn word_boundary_bonus(query: &str, candidate: &str) -> i64 {
    // Lines 105-132 from calculate_hybrid_score
    // ...
}
```

**Step 4: Simplify calculate_hybrid_score**

```rust
pub fn calculate_hybrid_score(
    skim: &SkimMatcherV2,
    query: &str,
    candidate: &str,
) -> i64 {
    let skim = skim_score(skim, query, candidate);
    let word_concat = word_concatenation_bonus(query, candidate);
    let lev = levenshtein_score(query, candidate);
    let word_bonus = word_boundary_bonus(query, candidate);
    let length_factor = length_penalty(query, candidate);

    combine_scores(skim, word_concat, lev, word_bonus, length_factor)
}
```

**Step 5: Run all Rust tests**

Run: `cd Zaplr/Rust && cargo test`
Expected: All 20+ fuzzy_matcher tests pass

**Step 6: Commit**

```bash
git add Zaplr/Rust/src/extractor/fuzzy_matcher.rs
git commit -m "refactor: extract scoring components from calculate_hybrid_score"
```

---

## Summary

| Phase | Task | Priority | Risk |
|-------|------|----------|------|
| 1 | Consolidate Swift logging | Critical | Low |
| 1 | Consolidate Rust logging | Critical | Low |
| 2 | Remove narrating comments | High | None |
| 3 | Simplify HotkeyManager | High | Low |
| 4 | Clean FFI comments | Medium | None |
| 5 | Simplify FilterStrategy | Low | Medium |
| 6 | Extract scoring functions | Low | Low |

**Estimated time:** 2-3 hours for Phases 1-4 (critical/high priority)
