# Keyboard Event Handler Consolidation Analysis

## Current State (8 handlers)

### ✅ MUST Keep Separate (Technical Limitations)

1. **CGEventTap** (HotkeyManager.swift)
   - **Why separate**: Only way to intercept system-reserved shortcuts
   - **Cannot merge**: Different API (Core Graphics C-level)
   - **USE CASE**: CMD+comma (macOS system reservation)

2. **RegisterEventHotKey** (HotkeyManager.swift x3)
   - **Why separate**: Only way to get global hotkeys when app not focused
   - **Cannot merge**: Carbon API, completely different event mechanism
   - **USE CASE**: Trigger hotkey (CMD+Shift+Option+Control+F from any app)

3. **Global Mouse Monitor** (ZaplrApp.swift)
   - **Why separate**: Cannot consume events (observe-only)
   - **Cannot merge**: Different matching type (.mouseDown vs .keyDown)
   - **USE CASE**: Hide overlay on mouse click (without blocking click)

4. **Global Mouse Monitor** (OverlayWindow.swift)
   - **Why separate**: Same as above, but specific to overlay clicks
   - **Could merge**: With ZaplrApp global mouse monitor ✓

5. **HotkeyRecorderView** (HotkeyRecorderView.swift)
   - **Why separate**: Only active during hotkey recording
   - **Should stay separate**: Modular component, context-specific

6. **KeyCodeDiscovery** (DEBUG only)
   - **Why separate**: Debug utility, normally disabled
   - **Should stay separate**: Not production code

### 🤔 COULD Consolidate

7. **Local Keyboard Monitor** (ZaplrApp.swift)
   - Handles: ESC, arrows, CMD+1-9, preferences check

8. **SearchView Monitor** (SearchView.swift)
   - Handles: Text field shortcuts, CMD+letters re-posting

**Analysis**: These two could theoretically merge, BUT:

#### Option A: Keep Separate (Current - RECOMMENDED)
**Pros**:
- SearchView is a reusable SwiftUI component
- Separation of concerns (app-level vs component-level)
- Easier to test and maintain
- Component can be reused in other contexts

**Cons**:
- Two monitors instead of one
- Slight overhead (negligible)

#### Option B: Merge into ZaplrApp
**Pros**:
- Single keyboard handler for local events
- Centralized logic

**Cons**:
- SearchView becomes less reusable
- Tight coupling between ZaplrApp and SearchView
- Harder to understand component boundaries
- Would need to pass many callbacks from ZaplrApp to SearchView

## Recommended Architecture

### Keep Current Structure BUT Improve Organization

```swift
// ZAPLR/Core/KeyboardEventManager.swift (NEW)
class KeyboardEventManager {
    // Centralized coordination (doesn't replace handlers)

    // 1. System Level
    private var systemLevelHandler: CGEventTap? // CMD+comma

    // 2. Global Hotkeys
    private var globalHotkeys: HotkeyManager // Trigger, Refresh

    // 3. App Level
    private var appMonitor: EventMonitor? // ESC, arrows, CMD+numbers
    private var mouseMonitor: EventMonitor? // Hide on click

    // 4. Component Level
    private var searchMonitor: EventMonitor? // SearchView specifics

    // Centralized state
    var isPreferencesOpen: Bool = false
    var isOverlayVisible: Bool = false

    // Coordination methods
    func shouldInterceptShortcut() -> Bool {
        return isOverlayVisible && !isPreferencesOpen
    }
}
```

### Why This Is Better

1. **Single Source of Truth** for state
   - `isPreferencesOpen` checked in one place
   - `isOverlayVisible` checked in one place

2. **Easier Debugging**
   - One class to look at for coordination
   - Clear ownership of state

3. **Keeps Technical Separation**
   - Still uses CGEventTap (required)
   - Still uses RegisterEventHotKey (required)
   - Still uses different monitors (required)

4. **Better Organization**
   - Central coordination without forcing API consolidation
   - Each handler still uses appropriate API

## What We Should NOT Do

### ❌ Bad Idea #1: Force Everything into One NSEvent Monitor

```swift
// DON'T DO THIS
NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
    // Try to handle CMD+comma here
    // ❌ Won't work - macOS intercepts it first

    // Try to handle trigger hotkey here
    // ❌ Won't work - app not focused

    // Try to observe mouse clicks here
    // ❌ Can't use .mouseDown in .keyDown monitor
}
```

**Why it fails**:
- Can't intercept system shortcuts (need CGEventTap)
- Can't handle global hotkeys when not focused (need RegisterEventHotKey)
- Can't observe without blocking (need global monitor)

### ❌ Bad Idea #2: Duplicate Logic

```swift
// DON'T DO THIS
// In ZaplrApp monitor:
if preferencesWindow?.isVisible { return event }

// In SearchView monitor:
if preferencesWindow?.isVisible { return event }

// ❌ State duplicated, can get out of sync
```

**Why it's bad**:
- State checks duplicated
- Easy to miss updates in one place
- Hard to maintain

## What We SHOULD Do

### ✅ Good Approach: Centralized State + Distributed Handlers

```swift
// KeyboardEventManager.swift (NEW)
class KeyboardEventManager {
    static let shared = KeyboardEventManager()

    // Single source of truth
    private(set) var isPreferencesOpen = false {
        didSet {
            debugLog("🔧 Preferences: \(isPreferencesOpen ? "OPEN" : "CLOSED")")
        }
    }

    private(set) var isOverlayVisible = false {
        didSet {
            debugLog("🔧 Overlay: \(isOverlayVisible ? "VISIBLE" : "HIDDEN")")
        }
    }

    // Coordination
    func shouldInterceptShortcuts() -> Bool {
        let shouldIntercept = isOverlayVisible && !isPreferencesOpen
        if !shouldIntercept {
            debugLog("🔧 Not intercepting: overlay=\(isOverlayVisible) prefs=\(isPreferencesOpen)")
        }
        return shouldIntercept
    }

    // Update methods
    func setPreferencesOpen(_ open: Bool) {
        isPreferencesOpen = open
    }

    func setOverlayVisible(_ visible: Bool) {
        isOverlayVisible = visible
    }
}

// Then in each monitor:
// ZaplrApp.swift
guard KeyboardEventManager.shared.shouldInterceptShortcuts() else { return event }

// SearchView.swift
guard KeyboardEventManager.shared.shouldInterceptShortcuts() else { return event }
```

**Benefits**:
1. Single check instead of duplicated logic
2. Centralized logging
3. Easy to add new conditions
4. Still uses multiple handlers (required)

## Implementation Plan (If We Want To Improve)

### Phase 1: Centralize State (Low Risk)
- Create `KeyboardEventManager` singleton
- Move state checks there
- Update all monitors to use it

### Phase 2: Consolidate Mouse Monitors (Low Risk)
- Merge two global mouse monitors into one
- Small simplification

### Phase 3: Document (Already Done!)
- Keep `keyboard-event-flow.md` updated
- Add architecture diagrams

### What NOT To Do
- ❌ Don't try to merge CGEventTap with NSEvent
- ❌ Don't try to merge RegisterEventHotKey with NSEvent
- ❌ Don't try to merge SearchView into ZaplrApp

## Conclusion

**Current architecture is actually GOOD because**:
1. Each handler uses the appropriate API for its use case
2. Technical limitations force separation
3. Modularity aids testing and reusability

**What we could improve**:
1. ✅ Centralize state management (KeyboardEventManager)
2. ✅ Merge duplicate mouse monitors
3. ✅ Better documentation (done!)

**What we should NOT change**:
1. ❌ Keep CGEventTap separate (technical requirement)
2. ❌ Keep RegisterEventHotKey separate (technical requirement)
3. ❌ Keep SearchView monitor separate (modularity)

The complexity comes from macOS's event system, not from poor design.
