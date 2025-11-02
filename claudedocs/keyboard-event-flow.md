# Keyboard Event Flow in Zaplr

## Overview

Zaplr has multiple layers of keyboard event interception. Understanding the order and priority is crucial for debugging shortcut issues.

## Event Flow Priority (Top to Bottom)

```
1. CGEventTap (System Level) - HIGHEST PRIORITY
   ↓
2. RegisterEventHotKey (Carbon Event Manager)
   ↓
3. NSEvent.addGlobalMonitorForEvents (App cannot see/modify)
   ↓
4. NSEvent.addLocalMonitorForEvents (App can see/modify/consume)
   ↓
5. NSResponder chain (window, view hierarchy)
   ↓
6. Application default behavior
```

## Current Implementation

### 1. CGEventTap - System Level (HotkeyManager.swift)

**File**: `ZAPLR/Core/HotkeyManager.swift:200`

**Purpose**: Intercept CMD+comma before macOS system reservation

**Priority**: HIGHEST - runs before ANY app receives the event

**What it intercepts**:
- CMD+comma (keyCode 43 for QWERTY, 46 for AZERTY)
- Only when CMD is pressed alone (no Shift/Option/Control)

**Code**:
```swift
func setupCmdCommaInterceptor() -> Bool {
    guard let eventTap = CGEvent.tapCreate(
        tap: .cgSessionEventTap,
        place: .headInsertEventTap, // Highest priority
        ...
    )
}
```

**Why needed**: macOS reserves CMD+comma for preferences, so RegisterEventHotKey can't catch it.

**Consumes event**: YES (returns `nil` to prevent propagation)

---

### 2. RegisterEventHotKey - Carbon Events (HotkeyManager.swift)

**File**: `ZAPLR/Core/HotkeyManager.swift:87,106,130`

**Purpose**: Global hotkeys that work even when Zaplr is not focused

**Priority**: High - runs before app-level monitors

**What it registers**:
1. **Trigger hotkey** (line 87): Default CMD+Shift+Option+Control+F
   - Opens Zaplr overlay on any app

2. **Refresh hotkey** (line 106): User-configurable
   - Rescans current app's UI elements

3. **Preferences hotkey** (line 130): CMD+Option+comma
   - DEPRECATED: Not used anymore (CGEventTap handles CMD+comma)

**Code**:
```swift
func registerHotkey(keyCode: UInt32, modifiers: UInt32) -> Bool {
    let registerStatus = RegisterEventHotKey(
        keyCode,
        modifiers,
        hotkeyID,
        GetApplicationEventTarget(),
        ...
    )
}
```

**Consumes event**: YES (events go to event handler callback)

**Event Handler**: `setupEventHandler()` at line 20
- Handles all RegisterEventHotKey events
- Dispatches to appropriate callbacks

---

### 3. Global Mouse Monitor (ZaplrApp.swift)

**File**: `ZAPLR/ZaplrApp.swift:140`

**Purpose**: Hide overlay on any mouse activity

**Priority**: Global (app cannot modify/consume these events)

**What it intercepts**:
- Left/right/other mouse clicks
- Scroll wheel
- Swipe gestures

**Code**:
```swift
NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .swipe]) { [weak self] _ in
    if self.overlayController.isVisible {
        self.overlayController.hide()
    }
}
```

**Consumes event**: NO (global monitors cannot consume)

---

### 4. Local Keyboard Monitor - ZaplrApp (ZaplrApp.swift)

**File**: `ZAPLR/ZaplrApp.swift:135`

**Purpose**: Handle overlay navigation and shortcuts

**Priority**: Local monitor (can consume events)

**Conditions checked**:
1. **Preferences window visible?** → Pass through (line 311)
2. **ESC key?** → Hide overlay
3. **Overlay visible?** → Continue, else pass through
4. **Arrow keys?** → Spatial navigation
5. **CMD+1-9?** → Quick element selection
6. **Other CMD+shortcuts?** → Forward to target app

**Code**:
```swift
NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
    return self?.handleKeyEvent(event) ?? event
}

private func handleKeyEvent(_ event: NSEvent) -> NSEvent? {
    // 1. Check preferences window
    if let preferencesWindow = self.preferencesWindow, preferencesWindow.isVisible {
        return event // Don't intercept
    }

    // 2. ESC key handling
    if event.keyCode == 53 { ... }

    // 3. Overlay visible check
    guard overlayController.isVisible else { return event }

    // 4. Handle navigation, numbers, etc.
}
```

**Consumes event**: YES for handled shortcuts, NO otherwise

---

### 5. Local Keyboard Monitor - SearchView (SearchView.swift)

**File**: `ZAPLR/UI/SearchView.swift:277`

**Purpose**: Handle search field shortcuts and text input

**Priority**: Local monitor (runs after ZaplrApp monitor)

**Conditions checked**:
1. **Text field has focus?** → Continue, else pass through
2. **Window is VISIBLE?** → Continue, else pass through (CRITICAL!)
3. **Window is overlay (floating level)?** → Continue, else pass through
4. **Arrow keys?** → Pass through (for text navigation)
5. **Option/Control shortcuts?** → Re-post to target app and hide
6. **CMD+1-5?** → Direct element selection
7. **CMD+letters?** → Re-post to target app and hide
8. **Return key?** → Submit with modifiers

**Code**:
```swift
eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
    guard let self = self else { return event }

    // 1. Check text field focus
    guard self.textField?.window?.firstResponder == self.textField?.currentEditor() else {
        return event
    }

    // 2. CRITICAL: Check window visibility
    guard let window = self.textField?.window, window.isVisible else {
        return event
    }

    // 3. Check if overlay window
    let isOverlayWindow = window.level == .floating || ...
    if !isOverlayWindow {
        return event
    }

    // 4-8. Handle various shortcuts
}
```

**Consumes event**: YES for handled shortcuts, NO otherwise

**Re-posting mechanism**:
```swift
// For CMD+letter shortcuts (like CMD+W, CMD+T)
if let cgEvent = event.cgEvent {
    cgEvent.post(tap: .cghidEventTap) // Re-post to system
}
overlayController.hide()
return nil // Consume original
```

---

### 6. Global Mouse Monitor - OverlayWindow (OverlayWindow.swift)

**File**: `ZAPLR/UI/OverlayWindow.swift:282`

**Purpose**: Hide overlay when clicking outside

**Priority**: Global

**What it intercepts**:
- Left/right mouse clicks outside overlay window

**Code**:
```swift
clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
    // Check if click is outside overlay
    self?.hide()
}
```

**Consumes event**: NO

---

### 7. Hotkey Recorder (HotkeyRecorderView.swift)

**File**: `ZAPLR/UI/HotkeyRecorderView.swift:127`

**Purpose**: Record user's custom hotkey in preferences

**Priority**: Local (only when recording)

**Active when**: User is setting a custom hotkey in preferences

**Code**:
```swift
eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
    // Record the pressed key and modifiers
    // Used for hotkey customization in preferences
}
```

**Consumes event**: YES while recording

---

### 8. KeyCode Discovery (DEBUG ONLY) (KeyCodeDiscovery.swift)

**File**: `ZAPLR/Utilities/KeyCodeDiscovery.swift:17,22,83`

**Purpose**: Debugging tool to discover keyCodes on different keyboards

**Priority**: Global + Local + RegisterEventHotKey

**Active when**: Uncommented in ZaplrApp.swift (normally disabled)

**Used for**: Finding keyCode 46 for AZERTY comma

---

## Common Issues and Solutions

### Issue 1: "Shortcuts intercepted in preferences window"

**Cause**: SearchView event monitor didn't check `window.isVisible`

**Solution**: Added visibility check at SearchView.swift:287
```swift
guard let window = self.textField?.window, window.isVisible else {
    return event
}
```

---

### Issue 2: "CMD+comma doesn't work"

**Cause**: macOS system reservation prevents RegisterEventHotKey from working

**Solution**: Use CGEventTap at system level (HotkeyManager.swift:200)

---

### Issue 3: "Shortcuts work on wrong keyboard layout"

**Cause**: Hardcoded keyCodes for US QWERTY

**Solution**: Support multiple keyCodes:
```swift
let possibleCommaCodes: Set<Int64> = [43, 46] // QWERTY and AZERTY
```

---

## Event Monitor Lifecycle

### Installation
1. **CGEventTap**: Created in `setupCmdCommaInterceptor()` (HotkeyManager)
2. **RegisterEventHotKey**: Created in `setupHotkeys()` (ZaplrApp)
3. **Local monitors**: Created in `applicationDidFinishLaunching()` (ZaplrApp)
4. **SearchView monitor**: Created when text field is installed

### Cleanup
1. **CGEventTap**: Disabled in `unregisterHotkey()` → `deinit`
2. **RegisterEventHotKey**: Unregistered in `unregisterHotkey()` → `deinit`
3. **Local monitors**: Never explicitly removed (weak self prevents leaks)

---

## Best Practices

### When adding new keyboard shortcuts:

1. **Decide priority level**:
   - System-wide override? → CGEventTap
   - Global hotkey? → RegisterEventHotKey
   - Overlay-specific? → Local monitor

2. **Check conditions**:
   - Always check overlay visibility
   - Always check preferences window
   - Always check window focus

3. **Consume or pass-through**:
   - Consume: `return nil`
   - Pass through: `return event`
   - Re-post: `cgEvent.post(tap: .cghidEventTap)` then `return nil`

4. **Add logging**:
   - Use `debugLog()` for troubleshooting
   - Log keyCode, modifiers, action taken

---

## Debugging Shortcuts

### Enable verbose logging:

1. Check `/tmp/zaplr-debug.log`
2. Look for:
   - `🔔 CGEventTap intercepted`
   - `🔔 HOTKEY EVENT RECEIVED`
   - `🔑 CMD+letter detected`
   - `🔑 Not in overlay window`

### Test procedure:

1. Open overlay → Test shortcut → Check if intercepted
2. Open preferences → Test shortcut → Should NOT be intercepted
3. Hide overlay → Test shortcut → Should NOT be intercepted

### Common log patterns:

**Working correctly**:
```
[07:47:52] 🔔 CGEventTap intercepted CMD+comma (keyCode 46)!
[07:47:52]    → Calling onPreferencesPressed
[07:47:52] ⚙️ Preferences hotkey pressed (from CGEventTap)
```

**Preferences window protection**:
```
// SearchView checks visibility → no log (event passed through)
// ZaplrApp checks preferences window → no log (event passed through)
```

**Overlay interception**:
```
[07:38:10] 🔑 CMD+letter detected: keyCode 6 - re-posting and hiding
[07:38:10]    ✅ Focus restored to: net.imput.helium
[07:38:10]    → Event re-posted to system
```
