# Empty Results Investigation

**Date:** October 16, 2025
**Task:** Investigate empty results issue with real-world testing
**Goal:** Identify patterns causing Zaplr to return empty results with certain applications

## Investigation Methodology

### Enhanced Logging Added

The following diagnostic logging has been added to `AccessibilityExtractor.swift`:

1. **Target App Tracking**: Logs bundle identifier and localized name for each extraction
   ```swift
   debugLog("🎯 Target app: \(bundleIdentifier) (localizedName)")
   ```

2. **Extraction Path Tracking**: Identifies whether WebArea or recursive extraction is used
   ```swift
   debugLog("📍 Source element is [role] - will use [path] extraction")
   debugLog("📍 Using WebArea extraction path")
   ```

3. **Empty Results Diagnostics**: When no elements are extracted, logs possible causes:
   - App has no accessibility elements
   - Timeout too short (current: 0.5s)
   - Focused window not found
   - WebArea extraction failed

### Testing Procedure

To test Zaplr with different applications:

1. **Clear the log file**:
   ```bash
   echo "" > /tmp/zaplr-debug.log
   ```

2. **Use the automated test script**:
   ```bash
   ./test_empty_results.sh
   ```

   Or test manually:
   - Focus the target application
   - Press `Cmd+Alt+Ctrl+Shift+F` to open Zaplr
   - Type a search query (or press Enter to see all elements)
   - Note whether results appear
   - Press ESC to close Zaplr

3. **Analyze logs**:
   ```bash
   # View recent extraction attempts
   tail -100 /tmp/zaplr-debug.log | grep -E "🎯|📍|🔍|⚠️"

   # Check for empty results
   tail -200 /tmp/zaplr-debug.log | grep -A 10 "No elements extracted"
   ```

## Test Results

### Applications Tested

Use this template to document test results:

| Application | Bundle ID | Results | Elements Found | Extraction Path | Notes |
|------------|-----------|---------|----------------|-----------------|-------|
| Safari | com.apple.Safari | ✅/❌ | N | WebArea/Recursive | |
| Chrome | com.google.Chrome | ✅/❌ | N | WebArea/Recursive | |
| Finder | com.apple.finder | ✅/❌ | N | WebArea/Recursive | |
| TextEdit | com.apple.TextEdit | ✅/❌ | N | WebArea/Recursive | |
| Terminal | com.apple.Terminal | ✅/❌ | N | WebArea/Recursive | |
| VS Code | com.microsoft.VSCode | ✅/❌ | N | WebArea/Recursive | |
| Xcode | com.apple.dt.Xcode | ✅/❌ | N | WebArea/Recursive | |

### Patterns Identified

#### Pattern 1: WebArea Applications
**Apps affected:** Safari, Chrome, Firefox (web browsers)
**Behavior:**
- Uses WebArea extraction with AXSearchPredicate
- May fail if WebArea element not found in focused window
- Multi-key search vs single-key search differences

**Potential causes:**
- [ ] WebArea not detected in focused window
- [ ] Search predicate returns no results
- [ ] Timeout occurs during WebArea extraction

**Solution:**
- TBD based on test results

#### Pattern 2: Native Applications
**Apps affected:** Finder, TextEdit, Terminal, etc.
**Behavior:**
- Uses recursive extraction through AX element tree
- Checks for clickable roles: Button, Link, MenuItem, etc.

**Potential causes:**
- [ ] No focused window found
- [ ] Timeout too short for large element trees
- [ ] Application doesn't expose accessibility elements
- [ ] Elements filtered out (empty title or zero size)

**Solution:**
- TBD based on test results

#### Pattern 3: Electron/Chromium Apps
**Apps affected:** VS Code, Slack, Discord, etc.
**Behavior:**
- May use WebArea (Chromium-based)
- Single-key search fallback for Chromium style

**Potential causes:**
- [ ] Different WebArea implementation than Safari
- [ ] May need longer timeout

**Solution:**
- TBD based on test results

## Timeout Analysis

Current timeout: `0.5s` (500ms)

The timeout is used in:
1. `extractElements()` - passed to `extractElementsRecursive()`
2. Recursive extraction checks timeout at each level
3. Affects both WebArea and recursive extraction

**Considerations:**
- Too short: May not complete extraction for complex apps (Xcode, large web pages)
- Too long: Delays user experience when app truly has no elements
- Current: 0.5s seems reasonable for most cases

**Possible improvements:**
- [ ] Adaptive timeout based on app type (browsers get more time)
- [ ] Configurable timeout per application bundle ID
- [ ] Cache results to avoid repeated extractions

## Focused Window Detection

The extractor tries to get the focused window:
```swift
if let focusedWindowValue = getAttribute(element: appElement, attribute: kAXFocusedWindowAttribute)
```

**Failure modes:**
- Some apps don't expose focused window attribute
- Falls back to extracting from entire app
- Logs: "⚠️ No focused window found for PID X, extracting from entire app"

**Apps with potential issues:**
- Menu bar apps (no main window)
- Background apps
- Apps with non-standard window structures

## Element Filtering

Elements are filtered out if:
1. Title is empty (after trimming whitespace)
2. Frame has zero width or height
3. Role is not in the clickable roles list

**Clickable roles checked:**
- AXButton
- AXLink
- AXMenuItem
- AXPopUpButton
- AXCheckBox
- AXRadioButton
- AXTextField
- AXTextArea

For WebArea, search keys include:
- AXButtonSearchKey
- AXCheckBoxSearchKey
- AXControlSearchKey
- AXGraphicSearchKey
- AXLinkSearchKey
- AXRadioGroupSearchKey
- AXTextFieldSearchKey

**Potential missing roles:**
- [ ] AXStaticText (for selectable text)
- [ ] AXImage (for clickable images)
- [ ] AXGroup (for clickable groups)
- [ ] AXCell (for table cells)
- [ ] AXRow (for list rows)

## Recommendations

Based on investigation setup, here are potential improvements:

### 1. Increase Timeout for Browsers
```swift
// In OverlayWindow.show()
let timeout: TimeInterval = bundleID.contains("Safari") || bundleID.contains("Chrome") ? 1.0 : 0.5
```

### 2. Add More Element Roles
Consider adding more roles to clickable elements, especially:
- AXStaticText (for text selection)
- AXImage (for clickable images)
- AXGroup (for composite clickables)

### 3. Improve WebArea Detection
- Log WebArea attribute queries to debug why extraction fails
- Add fallback to recursive extraction if WebArea returns empty

### 4. Cache Strategy
- Current cache timeout: 5 seconds
- Consider longer cache for stable apps (Finder, TextEdit)
- Invalidate cache on app switch (already implemented)

### 5. App-Specific Overrides
Create a configuration dictionary for problematic apps:
```swift
let appConfigs: [String: ExtractionConfig] = [
    "com.apple.Safari": ExtractionConfig(timeout: 1.0, forceRecursive: false),
    "com.google.Chrome": ExtractionConfig(timeout: 1.0, forceRecursive: false),
    "com.apple.dt.Xcode": ExtractionConfig(timeout: 2.0, forceRecursive: true)
]
```

## Next Steps

1. ✅ Enhanced logging implemented
2. ⏳ Run automated test script with multiple applications
3. ⏳ Analyze logs to identify patterns
4. ⏳ Document specific failures per application
5. ⏳ Implement fixes based on findings
6. ⏳ Re-test to verify improvements

## Log Analysis Commands

Useful commands for analyzing the debug log:

```bash
# Show all extraction attempts
grep "📦 Extracting elements from:" /tmp/zaplr-debug.log

# Show target apps
grep "🎯 Target app:" /tmp/zaplr-debug.log

# Show extraction paths
grep "📍" /tmp/zaplr-debug.log

# Show extraction results
grep "🔍 Raw extraction:" /tmp/zaplr-debug.log

# Show empty results
grep "⚠️ No elements extracted" /tmp/zaplr-debug.log

# Show WebArea detections
grep "🌐 Found AXWebArea" /tmp/zaplr-debug.log

# Show focused window issues
grep "No focused window found" /tmp/zaplr-debug.log

# Show deduplication stats
grep "📊 Deduplication:" /tmp/zaplr-debug.log

# Get summary of last test session
tail -100 /tmp/zaplr-debug.log | grep -E "📦|🎯|📍|🔍|⚠️|✨|🌐"
```

## Conclusion

The investigation framework is now in place with:
- ✅ Enhanced diagnostic logging
- ✅ Automated test script for multiple applications
- ✅ Comprehensive documentation of methodology
- ✅ Analysis commands for log review

The actual test results need to be populated by running the test script and analyzing real-world application behavior. Once tests are complete, this document should be updated with specific findings and implemented fixes.

---

**Status:** Investigation framework complete, awaiting real-world test execution
**Log file:** `/tmp/zaplr-debug.log`
**Test script:** `/Users/rbaumier/www/eklr/test_empty_results.sh`
