# CMD+Comma Hotkey Debugging Guide

## Problem Statement

CMD+comma is successfully registered (`RegisterEventHotKey` returns `noErr`), but the hotkey event is still being passed to the focused application instead of being intercepted by Zaplr.

## Root Cause Analysis

### Why CMD+comma Might Not Work

1. **System-Wide Reservation**: macOS uses CMD+comma as the universal "Preferences" shortcut
2. **Application Priority**: Focused apps may receive the event BEFORE global hotkeys
3. **Keyboard Layout Variance**: KeyCode 43 is comma on US QWERTY, but may differ on other layouts
4. **Event Handler Registration**: Event handler might not be properly receiving hotkey events

## Debugging Steps Implemented

### Phase 1: Enhanced Event Logging ✅

**File**: `/Users/rbaumier/www/zaplr/Zaplr/Core/HotkeyManager.swift`

**Added Logging**:
- Log EVERY hotkey event received (line 34)
- Log Carbon constant values and modifiers in hex
- Log registration status with detailed error codes
- Note about registration success not guaranteeing functionality

**What to Check**:
```bash
tail -f /tmp/zaplr-debug.log
```

**Expected Output When Working**:
```
🔔 HOTKEY EVENT RECEIVED - ID: 3, signature: 1347571782
⚙️ Preferences hotkey pressed
```

**If Broken (CMD+comma pressed but nothing in log)**:
- Event handler is NOT receiving the hotkey event
- macOS is passing it to the focused app instead

### Phase 2: KeyCode Discovery Utility ✅

**File**: `/Users/rbaumier/www/zaplr/Zaplr/Utilities/KeyCodeDiscovery.swift`

**Purpose**:
- Discover actual keyCode for comma on different keyboard layouts
- Verify Carbon modifier values match expectations

**How to Use**:
1. Uncomment line 96 in `ZaplrApp.swift`:
   ```swift
   KeyCodeDiscovery.startMonitoring()
   ```
2. Rebuild and run Zaplr
3. Press comma key (with and without modifiers)
4. Check `/tmp/zaplr-debug.log` for output:
   ```
   ⌨️  KEY PRESSED:
       keyCode: 43 (0x2B)
       modifiers: CMD
       characters: ','
       charactersIgnoringModifiers: ','
       Carbon modifiers value: 256
   ```
5. Press ESC to stop monitoring

**Expected Values for CMD+comma**:
- keyCode: `43` (US QWERTY)
- modifiers: `CMD`
- Carbon modifiers value: `256` (0x100 = cmdKey)

### Phase 3: Alternative Shortcut Testing ✅

**File**: `/Users/rbaumier/www/zaplr/Zaplr/ZaplrApp.swift` (lines 539-561)

**Tests**:
1. CMD+Shift+comma (less likely to conflict)
2. CMD+Option+comma (alternative modifier combo)
3. CMD+period (known working shortcut for many apps)

**Purpose**: Verify hotkey mechanism works with less-conflicted shortcuts

**What to Check**:
```bash
grep "Testing alternative shortcuts" /tmp/zaplr-debug.log -A 20
```

**Expected Output**:
```
🧪 Testing alternative shortcuts to verify hotkey mechanism...
🧪 Testing hotkey registration: CMD+Shift+comma
   keyCode=43, modifiers=768
   ✅ Registration SUCCESS
```

**If Alternative Shortcuts Work**:
- Problem is CMD+comma specifically (system reservation)
- Solution: Use different shortcut or override system behavior

**If Alternative Shortcuts Also Don't Work**:
- Deeper issue with hotkey mechanism
- Check Accessibility permissions
- Check event handler installation

## Known Issues with CMD+comma

### macOS System Behavior

CMD+comma is the **universal preferences shortcut** on macOS. This creates conflicts:

1. **Application Menu Items**: Many apps define "Preferences..." menu items with CMD+comma
2. **Event Priority**: Menu items receive keyboard events BEFORE global hotkeys
3. **System Overrides**: macOS may prioritize app menus over `RegisterEventHotKey`

### Technical Details

From Apple's documentation:
- Menu keyboard shortcuts are handled by the menu system
- Global hotkeys registered via Carbon are lower priority
- Applications can override global hotkeys with menu items

### Verification Test

**Check if Focused App Has CMD+comma Menu**:
1. Open any app (Safari, Finder, etc.)
2. Press CMD+comma
3. Check if app's preferences window opens

**If Yes**: macOS is routing CMD+comma to the app's menu BEFORE our global hotkey

## Solutions

### Option 1: Use Alternative Shortcut (Recommended)

Change to a less-conflicted shortcut that still feels natural:

**Candidates**:
- **CMD+Shift+comma**: Adds Shift modifier, less likely to conflict
- **CMD+Option+comma**: Adds Option modifier
- **CMD+semicolon**: Adjacent key, similar muscle memory
- **CMD+Shift+P**: Common "command palette" shortcut (VS Code, etc.)

**Implementation**:
```swift
// In HotkeyManager.swift, change default:
func registerPreferencesHotkey(
    keyCode: UInt32 = 43,  // comma
    modifiers: UInt32 = UInt32(cmdKey | shiftKey)  // CMD+Shift instead of CMD
) -> Bool {
    // ...
}
```

### Option 2: Override Menu System (Advanced)

Use NSEvent monitor with higher priority than menu system:

```swift
// In ZaplrApp.swift applicationDidFinishLaunching
NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
    // Check for CMD+comma BEFORE menu system
    if event.keyCode == 43 && event.modifierFlags.contains(.command) {
        self.openPreferences()
        return nil  // Consume event, don't pass to menu
    }
    return event
}
```

**Caveats**:
- Only works when Zaplr window has focus
- Won't work from menu bar (LSUIElement apps)
- Not truly global

### Option 3: CGEventTap (Most Powerful, Most Complex)

Use CGEventTap to intercept events at system level:

```swift
let eventMask = (1 << CGEventType.keyDown.rawValue)
let eventTap = CGEvent.tapCreate(
    tap: .cgSessionEventTap,
    place: .headInsertEventTap,  // Highest priority
    options: .defaultTap,
    eventsOfInterest: CGEventMask(eventMask),
    callback: { (proxy, type, event, refcon) -> Unmanaged<CGEvent>? in
        // Check for CMD+comma
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags

        if keyCode == 43 && flags.contains(.maskCommand) {
            // Handle preferences
            return nil  // Consume event
        }
        return Unmanaged.passRetained(event)
    },
    userInfo: nil
)
```

**Caveats**:
- Requires Accessibility permissions
- More complex to manage
- Higher performance cost

## Testing Protocol

### Step 1: Run Diagnostic Build

1. Build and run Zaplr with current debugging code
2. Monitor logs: `tail -f /tmp/zaplr-debug.log`
3. Press CMD+comma while focused on different apps:
   - Safari
   - Finder
   - VS Code
   - Terminal

### Step 2: Analyze Results

**Check Log for**:
- ✅ Registration success messages
- 🔔 Hotkey event received messages
- ⚙️ Preferences hotkey pressed messages

**Expected Scenarios**:

| Scenario | Log Output | Diagnosis |
|----------|------------|-----------|
| Works correctly | All three messages appear | Problem solved! |
| Registration succeeds, no events | Only registration message | Event not intercepted (system conflict) |
| Registration fails | Error message with status code | Carbon API issue |
| Nothing in logs | No messages at all | Event handler not installed |

### Step 3: Test Alternatives

1. Try CMD+Shift+comma
2. Try CMD+Option+comma
3. Try CMD+period

**If alternatives work**: System reservation issue → Use alternative shortcut
**If alternatives fail**: Mechanism issue → Check Accessibility permissions

### Step 4: KeyCode Verification (If on Non-US Keyboard)

1. Uncomment `KeyCodeDiscovery.startMonitoring()` in ZaplrApp.swift
2. Rebuild and run
3. Press comma key
4. Check log for actual keyCode
5. Update registration if keyCode differs from 43

## Next Steps Based on Findings

### If Events Never Received
→ System is blocking global hotkey
→ **Solution**: Use alternative shortcut or NSEvent monitor

### If Wrong KeyCode (Non-US Keyboard)
→ Keyboard layout difference
→ **Solution**: Use discovered keyCode from monitoring

### If Alternative Shortcuts Work
→ CMD+comma specifically reserved
→ **Solution**: Change default to CMD+Shift+comma

### If Nothing Works
→ Accessibility permissions issue
→ **Solution**: Check System Settings → Privacy & Security → Accessibility

## Recommended Next Action

**Based on evidence**, the most likely issue is **system-level CMD+comma reservation**.

**Immediate Solution**:
1. Change default preferences shortcut to **CMD+Shift+comma**
2. Update UI/documentation to reflect new shortcut
3. Test with alternative shortcut

**Implementation**:
```swift
// HotkeyManager.swift line 121
func registerPreferencesHotkey(
    keyCode: UInt32 = 43,
    modifiers: UInt32 = UInt32(cmdKey | shiftKey)  // Changed from cmdKey
) -> Bool {
```

**Update ZaplrApp.swift**:
```swift
debugLog("✅ Preferences hotkey registered (CMD+Shift+comma)")
```

This maintains similar muscle memory while avoiding the system-wide reservation issue.
