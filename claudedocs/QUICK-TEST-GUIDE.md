# Quick Test Guide - CMD+Comma Issue

## 🚀 Immediate Actions

### 1. Add KeyCodeDiscovery.swift to Xcode (REQUIRED)

The file exists but needs to be added to the project:

```bash
# File location (already created):
/Users/rbaumier/www/zaplr/Zaplr/Utilities/KeyCodeDiscovery.swift
```

**In Xcode**:
1. Open `Zaplr.xcodeproj`
2. Right-click `Utilities` folder in Project Navigator
3. Select "Add Files to Zaplr..."
4. Navigate to and select `KeyCodeDiscovery.swift`
5. Ensure "Copy items if needed" is UNCHECKED (file already in correct location)
6. Click "Add"

### 2. Build and Run

```bash
cd /Users/rbaumier/www/zaplr
# Build via Xcode: CMD+B
# Run: CMD+R
```

### 3. Open Debug Log in Terminal

```bash
tail -f /tmp/zaplr-debug.log
```

Keep this terminal window visible during testing.

## 🧪 Test Sequence

### Test 1: Current Implementation (CMD+comma)

1. Focus on **Safari** (or any app with Preferences menu)
2. Press **CMD+comma**
3. **Observe**:
   - Does Safari's preferences open? ❌ (Bad - system is blocking)
   - Does Zaplr's preferences open? ✅ (Good - hotkey works)
   - Check debug log for:
     ```
     🔔 HOTKEY EVENT RECEIVED - ID: 3, signature: 1347571782
     ⚙️ Preferences hotkey pressed
     ```

### Test 2: Verify Alternative Shortcuts

Check the debug log at startup for:

```
🧪 Testing alternative shortcuts to verify hotkey mechanism...
🧪 Testing hotkey registration: CMD+Shift+comma
   keyCode=43, modifiers=768
   ✅ Registration SUCCESS
🧪 Testing hotkey registration: CMD+Option+comma
   keyCode=43, modifiers=2304
   ✅ Registration SUCCESS
🧪 Testing hotkey registration: CMD+period
   keyCode=47, modifiers=256
   ✅ Registration SUCCESS
```

If you see `❌ Registration FAILED` for ANY alternative → Deeper mechanism issue.

### Test 3: Manual KeyCode Discovery (Optional)

**Only if Test 1 fails AND you're using non-US keyboard**

1. Uncomment line 96 in `/Users/rbaumier/www/zaplr/Zaplr/ZaplrApp.swift`:
   ```swift
   KeyCodeDiscovery.startMonitoring()
   ```
2. Rebuild (CMD+B) and run (CMD+R)
3. Press the **comma key** on your keyboard
4. Check debug log for:
   ```
   ⌨️  KEY PRESSED:
       keyCode: 43 (0x2B)  ← Should be 43 for comma
       modifiers: none
       characters: ','
   ```
5. Press **CMD+comma** together:
   ```
   ⌨️  KEY PRESSED:
       keyCode: 43 (0x2B)
       modifiers: CMD
       Carbon modifiers value: 256
   ```
6. Press **ESC** to stop monitoring
7. Comment out the line again

## 📊 Results Interpretation

### Scenario A: ✅ Working

**Log Shows**:
```
🔔 HOTKEY EVENT RECEIVED - ID: 3
⚙️ Preferences hotkey pressed
```

**Behavior**:
- Zaplr preferences window opens
- Safari/focused app does NOT open its preferences

**Action**: Problem solved! No changes needed.

---

### Scenario B: ❌ System Blocking (MOST LIKELY)

**Log Shows**:
```
✅ Preferences hotkey registered: keyCode=43, modifiers=256
🧪 Testing alternative shortcuts...
   ✅ Registration SUCCESS (for all alternatives)
```

**But When CMD+comma Pressed**:
- Nothing in debug log (no 🔔 event)
- Safari/focused app preferences window opens instead

**Diagnosis**: macOS is passing CMD+comma to focused app BEFORE our global hotkey.

**Solution**: Change default to CMD+Shift+comma

---

### Scenario C: ❌ Wrong KeyCode (Non-US Keyboard)

**KeyCode Discovery Shows**:
```
⌨️  KEY PRESSED:
    keyCode: 50 (0x32)  ← NOT 43!
    characters: ','
```

**Diagnosis**: Different keyboard layout uses different keyCode for comma.

**Solution**: Update registration to use correct keyCode.

---

### Scenario D: ❌ Mechanism Broken

**Log Shows**:
```
🧪 Testing hotkey registration: CMD+Shift+comma
   ❌ Registration FAILED - status: -9868
```

**Diagnosis**: Carbon hotkey system not working at all.

**Solution**: Check Accessibility permissions in System Settings.

## 🔧 Immediate Fix (If Scenario B)

### Change to CMD+Shift+comma

**File**: `/Users/rbaumier/www/zaplr/Zaplr/Core/HotkeyManager.swift`

**Line 121**:
```swift
// Change this:
func registerPreferencesHotkey(keyCode: UInt32 = 43, modifiers: UInt32 = UInt32(cmdKey)) -> Bool {

// To this:
func registerPreferencesHotkey(keyCode: UInt32 = 43, modifiers: UInt32 = UInt32(cmdKey | shiftKey)) -> Bool {
```

**File**: `/Users/rbaumier/www/zaplr/Zaplr/ZaplrApp.swift`

**Line 537**:
```swift
// Change this:
debugLog(prefsRegistered ? "✅ Preferences hotkey registered (CMD+comma)" : "❌ Preferences hotkey registration failed")

// To this:
debugLog(prefsRegistered ? "✅ Preferences hotkey registered (CMD+Shift+comma)" : "❌ Preferences hotkey registration failed")
```

Rebuild (CMD+B) and test again.

## 📋 Checklist

- [ ] Added `KeyCodeDiscovery.swift` to Xcode project
- [ ] Built successfully
- [ ] Opened debug log (`tail -f /tmp/zaplr-debug.log`)
- [ ] Tested CMD+comma (recorded results)
- [ ] Checked alternative shortcut test results in log
- [ ] Determined which scenario applies (A, B, C, or D)
- [ ] Applied fix if needed
- [ ] Retested after fix

## 🎯 Expected Outcome

After applying the fix (changing to CMD+Shift+comma), you should see:

```
✅ Preferences hotkey registered (CMD+Shift+comma)
```

And when pressing **CMD+Shift+comma**:
```
🔔 HOTKEY EVENT RECEIVED - ID: 3, signature: 1347571782
⚙️ Preferences hotkey pressed
🪟 Creating new preferences window
🪟 Preferences window shown
```

## 📞 If Still Not Working

Check these common issues:

1. **Accessibility Permissions**:
   - System Settings → Privacy & Security → Accessibility
   - Ensure Zaplr is in the list and enabled

2. **Process Running**:
   - Quit all instances of Zaplr
   - Rebuild and run from Xcode (not old build)

3. **Event Handler Not Installed**:
   - Check log for: `❌ Event handler setup failed`
   - If present, deeper Carbon API issue

4. **Clean Build**:
   ```
   # In Xcode: Product → Clean Build Folder (CMD+Shift+K)
   # Then rebuild (CMD+B)
   ```

## 📝 Report Results

After testing, document findings:

1. **Which scenario** (A, B, C, or D)?
2. **Log output** (copy relevant lines)
3. **Keyboard layout** (US QWERTY, French AZERTY, etc.)
4. **macOS version** (check in About This Mac)

This helps with further diagnosis if the issue persists.
