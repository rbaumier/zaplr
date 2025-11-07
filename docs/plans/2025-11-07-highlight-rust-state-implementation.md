# Highlight Rust State Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Migrate highlight rendering system to Rust state machine to fix double-border bug and simplify architecture

**Architecture:** Rust manages pure state (elements, selectedIndex, shortcutStartIndex) as single source of truth. Swift becomes stateless renderer that calculates colors from state on-the-fly. Rust returns StateDiff (FullRender/UpdateSelection/Hide) for efficient updates.

**Tech Stack:** Rust (FFI), Swift (Metal rendering, CALayer), existing zaplr-core crate

---

## Task 1: Create Rust State Machine Core

**Files:**
- Create: `zaplr-core/src/state.rs`
- Modify: `zaplr-core/src/lib.rs` (add `pub mod state;`)

**Step 1: Write Rust state struct**

```rust
// zaplr-core/src/state.rs
use std::ffi::CString;

#[derive(Debug, Clone)]
pub struct Element {
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
    pub title: String,
    pub label: String,
}

#[derive(Debug)]
pub struct State {
    elements: Vec<Element>,
    selected_index: usize,
    shortcut_start_index: usize,
    is_showing: bool,
}

impl State {
    pub fn new() -> Self {
        Self {
            elements: Vec::new(),
            selected_index: 0,
            shortcut_start_index: 0,
            is_showing: false,
        }
    }

    pub fn elements(&self) -> &[Element] {
        &self.elements
    }

    pub fn selected_index(&self) -> usize {
        self.selected_index
    }

    pub fn shortcut_start_index(&self) -> usize {
        self.shortcut_start_index
    }

    pub fn is_showing(&self) -> bool {
        self.is_showing
    }
}
```

**Step 2: Add Action enum**

```rust
// In zaplr-core/src/state.rs, add:

#[derive(Debug)]
pub enum Action {
    Show {
        elements: Vec<Element>,
        selected_index: usize,
        shortcut_start_index: usize,
    },
    SelectIndex(usize),
    Hide,
}
```

**Step 3: Add StateDiff enum**

```rust
// In zaplr-core/src/state.rs, add:

#[derive(Debug, Clone, PartialEq)]
pub enum StateDiff {
    FullRender,
    UpdateSelection { old_index: usize, new_index: usize },
    Hide,
}
```

**Step 4: Implement dispatch logic**

```rust
// In zaplr-core/src/state.rs, add to impl State:

pub fn dispatch(&mut self, action: Action) -> StateDiff {
    match action {
        Action::Show { elements, selected_index, shortcut_start_index } => {
            self.elements = elements;
            self.selected_index = selected_index;
            self.shortcut_start_index = shortcut_start_index;
            self.is_showing = true;
            StateDiff::FullRender
        }

        Action::SelectIndex(new_index) => {
            if !self.is_showing || new_index >= self.elements.len() {
                return StateDiff::FullRender; // Safety: shouldn't happen
            }

            let old_index = self.selected_index;
            if old_index == new_index {
                return StateDiff::UpdateSelection { old_index, new_index }; // No-op
            }

            self.selected_index = new_index;
            StateDiff::UpdateSelection { old_index, new_index }
        }

        Action::Hide => {
            self.is_showing = false;
            self.elements.clear();
            self.selected_index = 0;
            StateDiff::Hide
        }
    }
}
```

**Step 5: Add to lib.rs**

```rust
// In zaplr-core/src/lib.rs, add:
pub mod state;
```

**Step 6: Build to verify compilation**

Run: `cd zaplr-core && cargo build`
Expected: SUCCESS (no tests yet, just compilation check)

**Step 7: Commit**

```bash
git add zaplr-core/src/state.rs zaplr-core/src/lib.rs
git commit -m "feat(rust): add state machine core

- State struct with elements, selectedIndex, shortcutStartIndex
- Action enum (Show, SelectIndex, Hide)
- StateDiff enum (FullRender, UpdateSelection, Hide)
- dispatch() logic with state transitions"
```

---

## Task 2: Add Rust Unit Tests

**Files:**
- Create: `zaplr-core/src/state.rs` (tests module at bottom)

**Step 1: Write test for Show action**

```rust
// In zaplr-core/src/state.rs, add at bottom:

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_show_action_returns_full_render() {
        let mut state = State::new();

        let elements = vec![
            Element {
                x: 0.0, y: 0.0, width: 100.0, height: 50.0,
                title: "Find".to_string(),
                label: "Find ⌘1".to_string(),
            },
            Element {
                x: 0.0, y: 50.0, width: 100.0, height: 50.0,
                title: "Filter".to_string(),
                label: "Filter ⌘2".to_string(),
            },
        ];

        let diff = state.dispatch(Action::Show {
            elements: elements.clone(),
            selected_index: 0,
            shortcut_start_index: 0,
        });

        assert_eq!(diff, StateDiff::FullRender);
        assert_eq!(state.elements().len(), 2);
        assert_eq!(state.selected_index(), 0);
        assert_eq!(state.shortcut_start_index(), 0);
        assert!(state.is_showing());
    }
}
```

**Step 2: Run test**

Run: `cd zaplr-core && cargo test test_show_action_returns_full_render`
Expected: PASS

**Step 3: Write test for SelectIndex action**

```rust
// In tests module, add:

#[test]
fn test_select_index_returns_update_selection() {
    let mut state = State::new();

    // Setup: Show with 3 elements
    let elements = vec![
        Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A ⌘1".to_string() },
        Element { x: 0.0, y: 50.0, width: 100.0, height: 50.0, title: "B".to_string(), label: "B ⌘2".to_string() },
        Element { x: 0.0, y: 100.0, width: 100.0, height: 50.0, title: "C".to_string(), label: "C ⌘3".to_string() },
    ];

    state.dispatch(Action::Show {
        elements,
        selected_index: 0,
        shortcut_start_index: 0,
    });

    // Test: SelectIndex(2)
    let diff = state.dispatch(Action::SelectIndex(2));

    assert_eq!(diff, StateDiff::UpdateSelection { old_index: 0, new_index: 2 });
    assert_eq!(state.selected_index(), 2);
}

#[test]
fn test_select_same_index_is_noop() {
    let mut state = State::new();

    let elements = vec![
        Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
    ];

    state.dispatch(Action::Show { elements, selected_index: 0, shortcut_start_index: 0 });

    let diff = state.dispatch(Action::SelectIndex(0));

    assert_eq!(diff, StateDiff::UpdateSelection { old_index: 0, new_index: 0 });
    assert_eq!(state.selected_index(), 0);
}
```

**Step 4: Run tests**

Run: `cd zaplr-core && cargo test`
Expected: All tests PASS

**Step 5: Write test for Hide action**

```rust
// In tests module, add:

#[test]
fn test_hide_clears_state() {
    let mut state = State::new();

    let elements = vec![
        Element { x: 0.0, y: 0.0, width: 100.0, height: 50.0, title: "A".to_string(), label: "A".to_string() },
    ];

    state.dispatch(Action::Show { elements, selected_index: 0, shortcut_start_index: 0 });
    assert!(state.is_showing());

    let diff = state.dispatch(Action::Hide);

    assert_eq!(diff, StateDiff::Hide);
    assert!(!state.is_showing());
    assert_eq!(state.elements().len(), 0);
    assert_eq!(state.selected_index(), 0);
}
```

**Step 6: Run tests**

Run: `cd zaplr-core && cargo test`
Expected: All tests PASS

**Step 7: Commit**

```bash
git add zaplr-core/src/state.rs
git commit -m "test(rust): add state machine unit tests

- test_show_action_returns_full_render
- test_select_index_returns_update_selection
- test_select_same_index_is_noop
- test_hide_clears_state"
```

---

## Task 3: Create FFI Bindings

**Files:**
- Create: `zaplr-core/src/ffi/state_ffi.rs`
- Modify: `zaplr-core/src/ffi/mod.rs` (add `pub mod state_ffi;`)

**Step 1: Create FFI structs**

```rust
// zaplr-core/src/ffi/state_ffi.rs
use std::ffi::{CStr, CString, c_char};
use std::ptr;
use crate::state::{State, Action, StateDiff, Element as RustElement};

#[repr(C)]
pub struct StatePtr(*mut State);

#[repr(C)]
pub struct ElementFFI {
    pub x: f64,
    pub y: f64,
    pub width: f64,
    pub height: f64,
    pub title: *const c_char,
    pub label: *const c_char,
}

#[repr(C)]
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum StateDiffFFI {
    FullRender,
    UpdateSelection { old_index: usize, new_index: usize },
    Hide,
}

impl From<StateDiff> for StateDiffFFI {
    fn from(diff: StateDiff) -> Self {
        match diff {
            StateDiff::FullRender => StateDiffFFI::FullRender,
            StateDiff::UpdateSelection { old_index, new_index } => {
                StateDiffFFI::UpdateSelection { old_index, new_index }
            }
            StateDiff::Hide => StateDiffFFI::Hide,
        }
    }
}
```

**Step 2: Add state_create and state_destroy**

```rust
// In zaplr-core/src/ffi/state_ffi.rs, add:

#[no_mangle]
pub extern "C" fn state_create() -> StatePtr {
    let state = Box::new(State::new());
    StatePtr(Box::into_raw(state))
}

#[no_mangle]
pub extern "C" fn state_destroy(state: StatePtr) {
    if !state.0.is_null() {
        unsafe {
            let _ = Box::from_raw(state.0);
        }
    }
}
```

**Step 3: Add state_dispatch_show**

```rust
// In zaplr-core/src/ffi/state_ffi.rs, add:

#[no_mangle]
pub extern "C" fn state_dispatch_show(
    state: StatePtr,
    elements: *const ElementFFI,
    elements_count: usize,
    selected_index: usize,
    shortcut_start_index: usize,
) -> StateDiffFFI {
    if state.0.is_null() || elements.is_null() {
        return StateDiffFFI::Hide;
    }

    unsafe {
        let state_ref = &mut *state.0;

        // Convert FFI elements to Rust elements
        let elements_slice = std::slice::from_raw_parts(elements, elements_count);
        let rust_elements: Vec<RustElement> = elements_slice
            .iter()
            .map(|e| {
                let title = CStr::from_ptr(e.title).to_string_lossy().into_owned();
                let label = CStr::from_ptr(e.label).to_string_lossy().into_owned();

                RustElement {
                    x: e.x,
                    y: e.y,
                    width: e.width,
                    height: e.height,
                    title,
                    label,
                }
            })
            .collect();

        let diff = state_ref.dispatch(Action::Show {
            elements: rust_elements,
            selected_index,
            shortcut_start_index,
        });

        diff.into()
    }
}
```

**Step 4: Add state_dispatch_select_index and state_dispatch_hide**

```rust
// In zaplr-core/src/ffi/state_ffi.rs, add:

#[no_mangle]
pub extern "C" fn state_dispatch_select_index(
    state: StatePtr,
    index: usize,
) -> StateDiffFFI {
    if state.0.is_null() {
        return StateDiffFFI::Hide;
    }

    unsafe {
        let state_ref = &mut *state.0;
        let diff = state_ref.dispatch(Action::SelectIndex(index));
        diff.into()
    }
}

#[no_mangle]
pub extern "C" fn state_dispatch_hide(state: StatePtr) -> StateDiffFFI {
    if state.0.is_null() {
        return StateDiffFFI::Hide;
    }

    unsafe {
        let state_ref = &mut *state.0;
        let diff = state_ref.dispatch(Action::Hide);
        diff.into()
    }
}
```

**Step 5: Add state getters**

```rust
// In zaplr-core/src/ffi/state_ffi.rs, add:

#[no_mangle]
pub extern "C" fn state_get_selected_index(state: StatePtr) -> usize {
    if state.0.is_null() {
        return 0;
    }
    unsafe {
        let state_ref = &*state.0;
        state_ref.selected_index()
    }
}

#[no_mangle]
pub extern "C" fn state_get_shortcut_start_index(state: StatePtr) -> usize {
    if state.0.is_null() {
        return 0;
    }
    unsafe {
        let state_ref = &*state.0;
        state_ref.shortcut_start_index()
    }
}

#[no_mangle]
pub extern "C" fn state_get_elements_count(state: StatePtr) -> usize {
    if state.0.is_null() {
        return 0;
    }
    unsafe {
        let state_ref = &*state.0;
        state_ref.elements().len()
    }
}
```

**Step 6: Add to mod.rs**

```rust
// In zaplr-core/src/ffi/mod.rs, add:
pub mod state_ffi;
```

**Step 7: Build to verify**

Run: `cd zaplr-core && cargo build`
Expected: SUCCESS

**Step 8: Commit**

```bash
git add zaplr-core/src/ffi/state_ffi.rs zaplr-core/src/ffi/mod.rs
git commit -m "feat(rust): add FFI bindings for state machine

- state_create/destroy for lifecycle
- state_dispatch_show/select_index/hide for actions
- state_get_selected_index/shortcut_start_index/elements_count for getters
- ElementFFI and StateDiffFFI for C interop"
```

---

## Task 4: Create Swift StateMachine Bridge

**Files:**
- Create: `Zaplr/Rust/StateMachine.swift`

**Step 1: Define Swift StateDiff enum**

```swift
// Zaplr/Rust/StateMachine.swift
import Foundation

enum StateDiff {
    case fullRender
    case updateSelection(oldIndex: Int, newIndex: Int)
    case hide
}
```

**Step 2: Define Element struct**

```swift
// In Zaplr/Rust/StateMachine.swift, add:

struct StateElement {
    let frame: CGRect
    let title: String
    let label: String

    init(frame: CGRect, title: String, label: String) {
        self.frame = frame
        self.title = title
        self.label = label
    }
}
```

**Step 3: Add FFI imports**

```swift
// In Zaplr/Rust/StateMachine.swift, add at top:

// FFI types matching Rust
private struct ElementFFI {
    let x: Double
    let y: Double
    let width: Double
    let height: Double
    let title: UnsafePointer<CChar>
    let label: UnsafePointer<CChar>
}

private enum StateDiffFFI: UInt8 {
    case fullRender = 0
    case updateSelection = 1
    case hide = 2
}

private struct StateDiffFFIRaw {
    let tag: UInt8
    let old_index: UInt
    let new_index: UInt
}

// FFI function declarations
@_silgen_name("state_create")
private func state_create() -> OpaquePointer

@_silgen_name("state_destroy")
private func state_destroy(_ state: OpaquePointer)

@_silgen_name("state_dispatch_show")
private func state_dispatch_show(
    _ state: OpaquePointer,
    _ elements: UnsafePointer<ElementFFI>,
    _ count: UInt,
    _ selectedIndex: UInt,
    _ shortcutStartIndex: UInt
) -> StateDiffFFIRaw

@_silgen_name("state_dispatch_select_index")
private func state_dispatch_select_index(
    _ state: OpaquePointer,
    _ index: UInt
) -> StateDiffFFIRaw

@_silgen_name("state_dispatch_hide")
private func state_dispatch_hide(_ state: OpaquePointer) -> StateDiffFFIRaw

@_silgen_name("state_get_selected_index")
private func state_get_selected_index(_ state: OpaquePointer) -> UInt

@_silgen_name("state_get_shortcut_start_index")
private func state_get_shortcut_start_index(_ state: OpaquePointer) -> UInt
```

**Step 4: Create StateMachine class**

```swift
// In Zaplr/Rust/StateMachine.swift, add:

class StateMachine {
    private let statePtr: OpaquePointer
    private var elementStorage: [(title: UnsafeMutablePointer<CChar>, label: UnsafeMutablePointer<CChar>)] = []

    init() {
        self.statePtr = state_create()
    }

    deinit {
        // Clean up string storage
        for (title, label) in elementStorage {
            title.deallocate()
            label.deallocate()
        }
        elementStorage.removeAll()

        state_destroy(statePtr)
    }

    var selectedIndex: Int {
        return Int(state_get_selected_index(statePtr))
    }

    var shortcutStartIndex: Int {
        return Int(state_get_shortcut_start_index(statePtr))
    }
}
```

**Step 5: Add dispatchShow method**

```swift
// In StateMachine class, add:

func dispatchShow(elements: [StateElement], selectedIndex: Int, shortcutStartIndex: Int) -> StateDiff {
    // Clean up old string storage
    for (title, label) in elementStorage {
        title.deallocate()
        label.deallocate()
    }
    elementStorage.removeAll()

    // Convert Swift elements to FFI elements
    let ffiElements: [ElementFFI] = elements.map { element in
        let titleCStr = strdup(element.title)!
        let labelCStr = strdup(element.label)!
        elementStorage.append((titleCStr, labelCStr))

        return ElementFFI(
            x: Double(element.frame.origin.x),
            y: Double(element.frame.origin.y),
            width: Double(element.frame.size.width),
            height: Double(element.frame.size.height),
            title: UnsafePointer(titleCStr),
            label: UnsafePointer(labelCStr)
        )
    }

    let diffRaw = ffiElements.withUnsafeBufferPointer { buffer in
        state_dispatch_show(
            statePtr,
            buffer.baseAddress!,
            UInt(buffer.count),
            UInt(selectedIndex),
            UInt(shortcutStartIndex)
        )
    }

    return convertFFIDiff(diffRaw)
}

func dispatchSelectIndex(_ index: Int) -> StateDiff {
    let diffRaw = state_dispatch_select_index(statePtr, UInt(index))
    return convertFFIDiff(diffRaw)
}

func dispatchHide() -> StateDiff {
    let diffRaw = state_dispatch_hide(statePtr)
    return convertFFIDiff(diffRaw)
}

private func convertFFIDiff(_ raw: StateDiffFFIRaw) -> StateDiff {
    switch raw.tag {
    case 0: return .fullRender
    case 1: return .updateSelection(oldIndex: Int(raw.old_index), newIndex: Int(raw.new_index))
    case 2: return .hide
    default: return .hide
    }
}
```

**Step 6: Build to verify Swift compilation**

Run: `./build.sh 2>&1 | grep -E "(error:|warning:|BUILD SUCCEEDED)"`
Expected: BUILD SUCCEEDED

**Step 7: Commit**

```bash
git add Zaplr/Rust/StateMachine.swift
git commit -m "feat(swift): add StateMachine FFI bridge

- StateMachine class wrapping Rust state_* FFI functions
- StateElement struct for Swift-side element representation
- StateDiff enum matching Rust StateDiff
- Memory management for C string passing"
```

---

## Task 5: Refactor HighlightCoordinator to Use StateMachine

**Files:**
- Modify: `Zaplr/Services/HighlightCoordinator.swift`

**Step 1: Add StateMachine property**

```swift
// In HighlightCoordinator class, replace:
// private let renderer: HighlightRenderer
//
// // Track current state to diff changes
// private var currentResults: [SearchResult] = []
// private var currentSelectedIndex: Int = 0
// private var currentShortcutStartIndex: Int = 0
// private var isShowing: Bool = false

// With:
private let renderer: HighlightRenderer
private let stateMachine: StateMachine
```

**Step 2: Update init**

```swift
// Replace init() with:
init() {
    self.renderer = HighlightRenderer()
    self.stateMachine = StateMachine()
}
```

**Step 3: Refactor update() method**

```swift
// Replace entire update() method with:
func update(results: [SearchResult], selectedIndex: Int, shortcutStartIndex: Int, targetScreen: NSScreen?) {
    let timestamp = String(format: "%.3f", CFAbsoluteTimeGetCurrent().truncatingRemainder(dividingBy: 100))
    debugLog("[\(timestamp)] 🎯 HighlightCoordinator.update() - results: \(results.count), selectedIndex: \(selectedIndex)")

    if results.isEmpty {
        let diff = stateMachine.dispatchHide()
        applyDiff(diff, targetScreen: targetScreen)
        return
    }

    // Convert SearchResult to StateElement
    let elements = results.map { result in
        var title = result.element.title

        // Remove https://www. or https:// prefix
        if title.hasPrefix("https://www.") {
            title = String(title.dropFirst("https://www.".count))
        } else if title.hasPrefix("https://") {
            title = String(title.dropFirst("https://".count))
        }

        // Truncate title to 10 characters max
        let truncatedTitle = title.count > 10 ? String(title.prefix(10)) : title

        return StateElement(
            frame: result.element.frame,
            title: truncatedTitle,
            label: truncatedTitle  // Label will be computed by renderer with shortcut
        )
    }

    // Dispatch show action (Rust decides if FullRender or not)
    let diff = stateMachine.dispatchShow(
        elements: elements,
        selectedIndex: selectedIndex,
        shortcutStartIndex: shortcutStartIndex
    )

    applyDiff(diff, targetScreen: targetScreen)
}
```

**Step 4: Add applyDiff method**

```swift
// Add new method:
private func applyDiff(_ diff: StateDiff, targetScreen: NSScreen?) {
    switch diff {
    case .fullRender:
        debugLog("   → Full render from state")
        // TODO: renderer.renderFromState() - will implement in next task

    case .updateSelection(let oldIndex, let newIndex):
        debugLog("   → Update selection: \(oldIndex) → \(newIndex)")
        // TODO: renderer.updateSelection() - will implement in next task

    case .hide:
        debugLog("   → Hide")
        renderer.hide()
    }
}
```

**Step 5: Remove createHighlights method**

```swift
// Delete entire createHighlights() method (lines 59-111)
// This logic will move to renderer in next task
```

**Step 6: Build to verify**

Run: `./build.sh 2>&1 | grep -E "(error:|BUILD SUCCEEDED)"`
Expected: BUILD SUCCEEDED (warnings OK for TODO)

**Step 7: Commit**

```bash
git add Zaplr/Services/HighlightCoordinator.swift
git commit -m "refactor: use StateMachine in HighlightCoordinator

- Replace manual state tracking with StateMachine
- Remove currentResults/currentSelectedIndex state
- Dispatch actions to Rust, apply StateDiff
- Remove createHighlights (moves to renderer)"
```

---

## Task 6: Refactor HighlightRenderer for Mutable Highlights

**Files:**
- Modify: `Zaplr/Rendering/HighlightRenderer.swift`

**Step 1: Make Highlight properties mutable**

```swift
// In HighlightRenderer, find struct Highlight and change:
struct Highlight {
    let frame: CGRect
    var red: CGFloat      // Changed from let to var
    var green: CGFloat    // Changed from let to var
    var blue: CGFloat     // Changed from let to var
    let alpha: CGFloat
    var lineWidth: CGFloat    // Changed from let to var
    let connectionStart: CGPoint
    let connectionEnd: CGPoint
    let label: String?
    var fillAlpha: CGFloat    // Changed from let to var
}
```

**Step 2: Add renderFromState method**

```swift
// Add new method to HighlightRenderer:
func renderFromState(elements: [StateElement], selectedIndex: Int, shortcutStartIndex: Int, targetScreen: NSScreen?) {
    let timestamp = String(format: "%.3f", CFAbsoluteTimeGetCurrent().truncatingRemainder(dividingBy: 100))
    debugLog("[\(timestamp)] 🎨 renderFromState() - elements: \(elements.count), selectedIndex: \(selectedIndex)")

    // Generate highlights from state
    highlights = elements.enumerated().map { (index, element) in
        let isSelected = index == selectedIndex
        let style = HighlightRenderer.styleForSelection(isSelected: isSelected)

        // Add keyboard shortcut to label if in range
        let label: String
        if index >= shortcutStartIndex && index < shortcutStartIndex + 5 {
            let shortcutNumber = index - shortcutStartIndex + 1
            label = "\(element.label) ⌘\(shortcutNumber)"
        } else {
            label = element.label
        }

        return Highlight(
            frame: element.frame,
            red: style.red,
            green: style.green,
            blue: style.blue,
            alpha: 0.9,
            lineWidth: style.lineWidth,
            connectionStart: .zero,
            connectionEnd: .zero,
            label: label,
            fillAlpha: style.fillAlpha
        )
    }

    // Setup window and layers (reuse existing logic)
    setupHighlightWindow(targetScreen: targetScreen)
    setupTextLayers()

    highlightWindow?.orderFront(nil)
    metalView?.setNeedsDisplay(metalView?.bounds ?? .zero)
}
```

**Step 3: Update updateSelectionStyle to use mutable highlights**

```swift
// Replace updateSelectionStyle() method body with:
func updateSelectionStyle(oldIndex: Int, newIndex: Int) {
    let timestamp = String(format: "%.3f", CFAbsoluteTimeGetCurrent().truncatingRemainder(dividingBy: 100))

    guard isEnabled, oldIndex < highlights.count, newIndex < highlights.count else {
        debugLog("[\(timestamp)] ⚠️ updateSelectionStyle: invalid indices")
        return
    }

    debugLog("[\(timestamp)] 🎨 updateSelectionStyle: \(oldIndex) → \(newIndex)")

    // Update old index (deselect)
    let oldStyle = HighlightRenderer.styleForSelection(isSelected: false)
    highlights[oldIndex].red = oldStyle.red
    highlights[oldIndex].green = oldStyle.green
    highlights[oldIndex].blue = oldStyle.blue
    highlights[oldIndex].fillAlpha = oldStyle.fillAlpha
    highlights[oldIndex].lineWidth = oldStyle.lineWidth

    // Update new index (select)
    let newStyle = HighlightRenderer.styleForSelection(isSelected: true)
    highlights[newIndex].red = newStyle.red
    highlights[newIndex].green = newStyle.green
    highlights[newIndex].blue = newStyle.blue
    highlights[newIndex].fillAlpha = newStyle.fillAlpha
    highlights[newIndex].lineWidth = newStyle.lineWidth

    // Update text layer colors
    for index in [oldIndex, newIndex] {
        if index < highlightLayers.count, let textLayer = highlightLayers[index].textLayer {
            let isSelected = index == newIndex
            let style = HighlightRenderer.styleForSelection(isSelected: isSelected)
            textLayer.backgroundColor = CGColor(
                red: style.red,
                green: style.green,
                blue: style.blue,
                alpha: 0.8
            )
        }
    }

    // Trigger Metal redraw with updated highlights
    metalView?.setNeedsDisplay(metalView?.bounds ?? .zero)
}
```

**Step 4: Remove currentSelectedIndex tracking**

```swift
// Find and delete:
// private var currentSelectedIndex: Int = 0

// Remove all references to currentSelectedIndex:
// - In show() method, delete: currentSelectedIndex = 0
// - In updateSelectionStyle(), delete: let oldIndex = currentSelectedIndex; currentSelectedIndex = selectedIndex
```

**Step 5: Build to verify**

Run: `./build.sh 2>&1 | grep -E "(error:|BUILD SUCCEEDED)"`
Expected: BUILD SUCCEEDED

**Step 6: Commit**

```bash
git add Zaplr/Rendering/HighlightRenderer.swift
git commit -m "refactor: make HighlightRenderer stateless with mutable highlights

- Change Highlight struct to use var for red/green/blue/fillAlpha/lineWidth
- Add renderFromState() for full render from state
- Update updateSelectionStyle() to mutate highlights[] directly
- Remove currentSelectedIndex tracking (state lives in Rust)"
```

---

## Task 7: Wire Up HighlightCoordinator applyDiff

**Files:**
- Modify: `Zaplr/Services/HighlightCoordinator.swift`

**Step 1: Complete applyDiff implementation**

```swift
// Replace applyDiff() method with:
private func applyDiff(_ diff: StateDiff, targetScreen: NSScreen?) {
    switch diff {
    case .fullRender:
        debugLog("   → Full render from state")

        // Get elements from state machine
        // Note: For now we'll store elements temporarily,
        // but ideally renderer would query StateMachine directly
        // This is a bridge solution until we refactor further

        // For now, convert stored results to StateElement
        // (This is temporary - will be cleaned up later)
        let elements = currentResults.map { result in
            var title = result.element.title
            if title.hasPrefix("https://www.") {
                title = String(title.dropFirst("https://www.".count))
            } else if title.hasPrefix("https://") {
                title = String(title.dropFirst("https://".count))
            }
            let truncatedTitle = title.count > 10 ? String(title.prefix(10)) : title

            return StateElement(
                frame: result.element.frame,
                title: truncatedTitle,
                label: truncatedTitle
            )
        }

        renderer.renderFromState(
            elements: elements,
            selectedIndex: stateMachine.selectedIndex,
            shortcutStartIndex: stateMachine.shortcutStartIndex,
            targetScreen: targetScreen
        )

    case .updateSelection(let oldIndex, let newIndex):
        debugLog("   → Update selection: \(oldIndex) → \(newIndex)")
        renderer.updateSelectionStyle(oldIndex: oldIndex, newIndex: newIndex)

    case .hide:
        debugLog("   → Hide")
        renderer.hide()
    }
}
```

**Step 2: Store currentResults temporarily**

```swift
// Add back temporary storage (will be removed later):
// At top of class, add:
private var currentResults: [SearchResult] = []

// In update() method, after converting to elements, add:
self.currentResults = results
```

**Step 3: Build to verify**

Run: `./build.sh 2>&1 | grep -E "(error:|BUILD SUCCEEDED)"`
Expected: BUILD SUCCEEDED

**Step 4: Test manually**

Run: Build and launch app
Test: Opt+I
Expected: Highlights show correctly with no double borders

Run: Navigate with arrow keys
Expected: Selection updates smoothly

**Step 5: Commit**

```bash
git add Zaplr/Services/HighlightCoordinator.swift
git commit -m "feat: wire up applyDiff to renderer

- Implement FullRender case calling renderFromState
- Implement UpdateSelection case calling updateSelectionStyle
- Temporarily store currentResults for element conversion
- Full state-driven rendering flow now working"
```

---

## Task 8: Clean Up Debug Logs

**Files:**
- Modify: `Zaplr/Services/HighlightCoordinator.swift`
- Modify: `Zaplr/Rendering/HighlightRenderer.swift`

**Step 1: Remove excessive debug logs from HighlightCoordinator**

```swift
// In HighlightCoordinator.swift, remove or reduce:
// - Color trace logs (🎨 createHighlights logs with RGB values)
// - Keep only high-level operation logs
```

**Step 2: Remove excessive debug logs from HighlightRenderer**

```swift
// In HighlightRenderer.swift:
// - Remove frame-by-frame Metal logs
// - Keep only important state change logs
```

**Step 3: Build and test**

Run: `./build.sh && tail -f /tmp/zaplr-debug.log`
Test: Opt+I, navigate
Expected: Clean, readable logs without spam

**Step 4: Commit**

```bash
git add Zaplr/Services/HighlightCoordinator.swift Zaplr/Rendering/HighlightRenderer.swift
git commit -m "cleanup: remove excessive debug logs

- Keep high-level operation logs
- Remove frame-by-frame Metal rendering logs
- Remove verbose color trace logs"
```

---

## Task 9: Integration Testing

**Files:**
- Manual testing (no new files)

**Step 1: Test initial render (Opt+I)**

Run: Launch app, press Opt+I
Expected:
- No double borders (green+yellow)
- First element is green (selected)
- Elements 2-5 have keyboard shortcuts ⌘2-⌘5
- All elements have yellow border except selected

**Step 2: Test navigation (arrow keys)**

Run: Press arrow down/up/left/right
Expected:
- Selection moves correctly
- Only 2 elements change color (old deselects, new selects)
- No flashing or artifacts
- Smooth 60fps rendering

**Step 3: Test mode toggle (Opt+I from .all mode)**

Run: Opt+Z (show all), then Opt+I (input mode)
Expected:
- Instant switch (cache hit)
- Correct elements shown (only inputs)
- First input selected
- No flash

**Step 4: Test hide (Esc)**

Run: Opt+I, then Esc
Expected:
- All highlights disappear
- Window closes
- No memory leaks

**Step 5: Document any issues**

If issues found: Create new tasks to fix them
If all pass: Proceed to commit

**Step 6: Commit**

```bash
git add .
git commit -m "test: verify highlight system refactor

Manual testing complete:
- ✅ Initial render (no double borders)
- ✅ Navigation (granular updates work)
- ✅ Mode toggle (instant cache switch)
- ✅ Hide (clean cleanup)

All tests passing, refactor complete."
```

---

## Success Criteria

- ✅ No double borders on initial render (Opt+I)
- ✅ Navigation updates only 2 elements (granular updates)
- ✅ Single source of truth (Rust State)
- ✅ Clean separation: Rust=Model, Swift=View
- ✅ HighlightRenderer is stateless (no currentSelectedIndex)
- ✅ All manual tests pass
- ✅ Performance unchanged or better

## Next Steps (Future Improvements)

1. **Remove currentResults from HighlightCoordinator**: Store elements in Rust State, query on demand
2. **Add proper Element getter FFI**: Avoid converting SearchResult → StateElement multiple times
3. **Add Rust unit tests for FFI**: Verify memory safety and string handling
4. **Profile performance**: Measure FFI overhead vs. old approach
5. **Consider caching StateElement conversion**: If performance matters

---

## Execution Notes

**Estimated time:** 3-4 hours
**Risk level:** Medium (FFI, state machine logic, rendering changes)
**Testing strategy:** Manual testing at each phase, integration test at end

**If stuck:**
- Check FFI string ownership (common bug)
- Verify StateDiff matches Rust enum exactly
- Use `lldb` to inspect Rust state if crashes occur
