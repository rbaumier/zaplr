# Highlight System Refactor: Rust State Machine

**Date:** 2025-11-07
**Status:** Design approved, ready for implementation

## Problem Statement

Current highlight system has architectural issues:
1. **Double borders on initial render** (Opt+I shows green+yellow borders on some elements)
2. **updateSelectionStyle() broken** - mutations don't work because highlights[] struct is immutable
3. **No single source of truth** - state scattered between HighlightCoordinator and HighlightRenderer
4. **Complex diffing logic** in Swift that's hard to maintain

## Solution: Rust State Machine + Swift Renderer

Separate concerns:
- **Rust = Model**: Pure state machine managing elements[], selectedIndex, shortcutStartIndex
- **Swift = View**: Stateless renderer that draws from state

## Architecture

```
┌─────────────────┐
│ OverlayWindow   │ Swift UI Layer (user actions)
└────────┬────────┘
         │ Actions: Show(elements), SelectIndex(idx), Hide
         ↓
┌─────────────────┐
│ Rust State      │ Pure State Machine (no UI logic)
│ Machine (FFI)   │ Returns: (State, StateDiff)
└────────┬────────┘
         │ StateDiff: FullRender | UpdateSelection | Hide
         ↓
┌─────────────────┐
│ HighlightCoord  │ Interprets Diff, calls renderer
│ (Swift)         │
└────────┬────────┘
         │
         ↓
┌─────────────────┐
│ HighlightRender │ Renders from State
│ (Metal/CALayer) │ Calculates colors on-the-fly from selectedIndex
└─────────────────┘
```

## Rust State Machine

### State Structure
```rust
struct State {
    elements: Vec<Element>,
    selected_index: usize,
    shortcut_start_index: usize,
    is_showing: bool,
}

#[repr(C)]
struct Element {
    frame: CGRect,           // x, y, width, height
    title: *const c_char,    // Titre tronqué (ownership: Rust owns, Swift borrows)
    label: *const c_char,    // "Find ⌘1" (ownership: Rust owns, Swift borrows)
}
```

### Actions
```rust
enum Action {
    Show {
        elements: Vec<Element>,
        selected_index: usize,
        shortcut_start_index: usize,
    },
    SelectIndex(usize),
    Hide,
}
```

### State Diff (returned to Swift)
```rust
#[repr(C)]
enum StateDiff {
    FullRender,  // Initial render - regenerate everything
    UpdateSelection { old_index: usize, new_index: usize },  // Granular update
    Hide,
}
```

### FFI Interface
```rust
#[no_mangle]
pub extern "C" fn state_create() -> StatePtr;

#[no_mangle]
pub extern "C" fn state_dispatch(state: StatePtr, action: Action) -> StateDiff;

#[no_mangle]
pub extern "C" fn state_get_elements(state: StatePtr, out_count: *mut usize) -> *const Element;

#[no_mangle]
pub extern "C" fn state_get_selected_index(state: StatePtr) -> usize;

#[no_mangle]
pub extern "C" fn state_get_shortcut_start_index(state: StatePtr) -> usize;

#[no_mangle]
pub extern "C" fn state_destroy(state: StatePtr);
```

## Swift Integration

### StateMachine Bridge
```swift
class StateMachine {
    private let statePtr: OpaquePointer

    init() {
        statePtr = state_create()
    }

    deinit {
        state_destroy(statePtr)
    }

    func dispatch(_ action: Action) -> StateDiff {
        return state_dispatch(statePtr, action)
    }

    func getElements() -> [Element] {
        var count: Int = 0
        let ptr = state_get_elements(statePtr, &count)
        return Array(UnsafeBufferPointer(start: ptr, count: count))
    }

    var selectedIndex: Int {
        return state_get_selected_index(statePtr)
    }

    var shortcutStartIndex: Int {
        return state_get_shortcut_start_index(statePtr)
    }
}
```

### HighlightCoordinator (Simplified)
```swift
class HighlightCoordinator {
    private let stateMachine: StateMachine
    private let renderer: HighlightRenderer

    init() {
        self.stateMachine = StateMachine()
        self.renderer = HighlightRenderer()
    }

    func show(elements: [UIElement], selectedIndex: Int, shortcutStartIndex: Int) {
        // Convert UIElement to FFI Element
        let ffiElements = elements.map { Element($0) }

        // Dispatch action to Rust
        let diff = stateMachine.dispatch(.show(
            elements: ffiElements,
            selectedIndex: selectedIndex,
            shortcutStartIndex: shortcutStartIndex
        ))

        // Apply diff
        applyDiff(diff)
    }

    func selectIndex(_ index: Int) {
        let diff = stateMachine.dispatch(.selectIndex(index))
        applyDiff(diff)
    }

    func hide() {
        let diff = stateMachine.dispatch(.hide)
        applyDiff(diff)
    }

    private func applyDiff(_ diff: StateDiff) {
        switch diff {
        case .fullRender:
            let elements = stateMachine.getElements()
            let selectedIndex = stateMachine.selectedIndex
            renderer.render(elements: elements, selectedIndex: selectedIndex)

        case .updateSelection(let old, let new):
            renderer.updateSelection(oldIndex: old, newIndex: new)

        case .hide:
            renderer.hide()
        }
    }
}
```

### HighlightRenderer (Stateless)
```swift
class HighlightRenderer {
    private var highlights: [Highlight] = []  // Mutable storage

    struct Highlight {
        let frame: CGRect
        var red: CGFloat      // Mutable for updateSelection
        var green: CGFloat
        var blue: CGFloat
        var fillAlpha: CGFloat
        var lineWidth: CGFloat
        let label: String
    }

    // Full render from state
    func render(elements: [Element], selectedIndex: Int) {
        // Generate highlights from state
        highlights = elements.enumerated().map { (index, element) in
            let isSelected = index == selectedIndex
            let style = styleForSelection(isSelected: isSelected)

            return Highlight(
                frame: element.frame,
                red: style.red,
                green: style.green,
                blue: style.blue,
                fillAlpha: style.fillAlpha,
                lineWidth: style.lineWidth,
                label: element.label
            )
        }

        // Create CATextLayers
        setupTextLayers()

        // Show window
        highlightWindow?.orderFront(nil)

        // Trigger Metal redraw
        metalView?.setNeedsDisplay()
    }

    // Granular update (navigation)
    func updateSelection(oldIndex: Int, newIndex: Int) {
        // Update only the 2 affected highlights
        for index in [oldIndex, newIndex] {
            let isSelected = index == newIndex
            let style = styleForSelection(isSelected: isSelected)

            highlights[index].red = style.red
            highlights[index].green = style.green
            highlights[index].blue = style.blue
            highlights[index].fillAlpha = style.fillAlpha
            highlights[index].lineWidth = style.lineWidth

            // Update CATextLayer background color
            if let textLayer = highlightLayers[index].textLayer {
                textLayer.backgroundColor = CGColor(
                    red: style.red,
                    green: style.green,
                    blue: style.blue,
                    alpha: 0.8
                )
            }
        }

        // Trigger Metal redraw (will use updated highlights[])
        metalView?.setNeedsDisplay()
    }

    func hide() {
        // Clean up layers
        for layer in highlightLayers {
            layer.textLayer?.removeFromSuperlayer()
        }
        highlightLayers.removeAll()
        highlights = []

        // Hide window
        highlightWindow?.orderOut(nil)
    }
}
```

### Metal Rendering (Unchanged)
```swift
private func drawHighlights(in renderEncoder: MTLRenderCommandEncoder, screenSize: CGSize) {
    for highlight in highlights {
        // Draw fill if selected
        if highlight.fillAlpha > 0.0 {
            drawRect(highlight.frame,
                    red: highlight.red,
                    green: highlight.green,
                    blue: highlight.blue,
                    alpha: highlight.fillAlpha,
                    lineWidth: 0.0,
                    filled: true, ...)
        }

        // Draw border
        drawRect(highlight.frame,
                red: highlight.red,
                green: highlight.green,
                blue: highlight.blue,
                alpha: 0.9,
                lineWidth: highlight.lineWidth,
                filled: false, ...)
    }
}
```

## Flow Examples

### Initial Render (Opt+I)
1. `OverlayWindow.toggleInputFilterMode()`
2. Convert `searchService.allElements` → `[Element]`
3. `stateMachine.dispatch(.show(elements, selectedIndex: 0, shortcutStartIndex: 0))`
4. Rust returns `StateDiff.FullRender`
5. `renderer.render(stateMachine.getElements(), selectedIndex: 0)`
6. Renderer creates `highlights[]` with correct colors based on `selectedIndex`
7. Metal draws from `highlights[]`

### Navigation (Arrow Key)
1. `OverlayWindow.moveSelection(.down)`
2. Calculate `newIndex` using spatial navigation
3. `stateMachine.dispatch(.selectIndex(newIndex))`
4. Rust returns `StateDiff.UpdateSelection(old: 0, new: 2)`
5. `renderer.updateSelection(oldIndex: 0, newIndex: 2)`
6. Renderer mutates `highlights[0]` (→ YELLOW) and `highlights[2]` (→ GREEN)
7. Metal redraws with updated `highlights[]`

## Benefits

1. **Single source of truth**: Rust State owns all state
2. **No diffing in Swift**: Rust computes StateDiff
3. **Simple renderer**: Swift just renders from state
4. **Type safety**: Rust enum for actions/diffs
5. **Testability**: Rust state machine easily testable without UI
6. **Performance**: Granular updates still work, but correctly

## Migration Strategy

### Phase 1: Rust State Machine
- Create `zaplr-core/src/state.rs`
- Implement `State`, `Action`, `StateDiff`
- Add FFI bindings
- Unit tests in Rust

### Phase 2: Swift Bridge
- Create `StateMachine.swift` wrapper
- FFI memory management (create/destroy)
- Integration tests

### Phase 3: Refactor HighlightCoordinator
- Replace diffing logic with `stateMachine.dispatch()`
- Keep existing `renderer` calls for now

### Phase 4: Refactor HighlightRenderer
- Remove `currentSelectedIndex` tracking
- Make `highlights[]` mutable (var properties)
- `render()` for full render
- `updateSelection()` for granular updates

### Phase 5: Cleanup
- Remove old `createHighlights()` from HighlightCoordinator
- Remove unused diffing logic
- Remove debug logs

### Phase 6: Testing
- Test Opt+I (full render)
- Test navigation (granular updates)
- Verify no double borders
- Verify performance

## Risks & Mitigations

**Risk 1**: FFI overhead for every action
**Mitigation**: StateDiff minimizes data transfer, only indices returned

**Risk 2**: String ownership (title/label)
**Mitigation**: Rust owns strings, Swift borrows pointers (no copy)

**Risk 3**: Breaking existing behavior
**Mitigation**: Incremental migration, keep old code until new code tested

## Success Criteria

- ✅ No double borders on initial render (Opt+I)
- ✅ Navigation updates only 2 elements (granular)
- ✅ Single source of truth (Rust State)
- ✅ Clean separation: Rust=Model, Swift=View
- ✅ All existing tests pass
- ✅ Performance unchanged or better

## Files to Modify

### New Files
- `zaplr-core/src/state.rs` - Rust state machine
- `zaplr-core/src/ffi/state.rs` - FFI bindings
- `Zaplr/Rust/StateMachine.swift` - Swift bridge

### Modified Files
- `Zaplr/Services/HighlightCoordinator.swift` - Use StateMachine
- `Zaplr/Rendering/HighlightRenderer.swift` - Stateless renderer
- `Zaplr/UI/OverlayWindow.swift` - Call stateMachine.dispatch()

### Removed
- Diffing logic from HighlightCoordinator
- currentSelectedIndex from HighlightRenderer
- Redundant state tracking
