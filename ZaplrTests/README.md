# Zaplr Tests

## Test Structure

### Unit Tests
- `HotkeyManagerTests.swift` - Basic hotkey manager structure tests
- `AccessibilityExtractorTests.swift` - Accessibility extraction tests
- `FuzzyMatcherTests.swift` - Fuzzy search algorithm tests

### Integration Tests
- `KeyboardWorkflowIntegrationTests.swift` - End-to-end keyboard workflow tests

## Running Integration Tests

The keyboard workflow integration tests simulate real keyboard events to verify the complete user experience. These tests require special setup:

### Prerequisites

1. **Accessibility Permissions**
   - Open System Settings → Privacy & Security → Accessibility
   - Add Xcode (or your test runner) to the allowed apps
   - Grant permission

2. **Test Environment Setup**
   - Launch Zaplr and keep it running in the background
   - Open a test application (Safari, TextEdit, Finder, etc.)
   - Make sure the test application is focused (frontmost)

3. **Xcode Configuration**
   - Tests should be run **one at a time** (not in parallel)
   - Disable parallel testing: Edit Scheme → Test → Options → uncheck "Execute in parallel"

### Running Tests

#### Option 1: Manual Test Script (Recommended for Integration Tests)

For keyboard workflow tests, we provide a guided manual test script that monitors logs in real-time:

```bash
cd ZaplrTests
./manual-test-keyboard-workflow.sh
```

The script will:
1. ✅ Verify Zaplr is running
2. ✅ Check that another app is focused
3. 📋 Guide you through each test step
4. 📊 Monitor debug logs in real-time
5. ✅ Verify all checkpoints passed

**Advantages:**
- No Xcode required
- Real-time log monitoring
- Interactive verification
- Works with LSUIElement apps

#### Option 2: From Xcode

1. Open `Zaplr.xcodeproj` in Xcode
2. Select the test file: `KeyboardWorkflowIntegrationTests.swift`
3. Click the diamond icon next to the test function name
4. Or press `Cmd+U` to run all tests

#### Option 2: From Command Line

```bash
# Run all tests
xcodebuild test -scheme Zaplr -destination 'platform=macOS'

# Run specific test class
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/KeyboardWorkflowIntegrationTests

# Run specific test method
xcodebuild test -scheme Zaplr -destination 'platform=macOS' -only-testing:ZaplrTests/KeyboardWorkflowIntegrationTests/testCompleteKeyboardWorkflow
```

### Test Cases

#### `testCompleteKeyboardWorkflow()`

Tests the complete keyboard workflow that users experience:

1. **Trigger Hotkey** (CMD+Shift+Option+Control+F)
   - Verifies overlay appears
   - Checks `KeyboardEventManager.isOverlayVisible == true`

2. **CMD+comma**
   - Verifies preferences window opens
   - Checks `KeyboardEventManager.isPreferencesOpen == true`
   - Checks overlay is hidden (`isOverlayVisible == false`)

3. **CMD+W**
   - Verifies preferences window closes
   - Checks `KeyboardEventManager.isPreferencesOpen == false`

4. **Focus Restoration**
   - Verifies focus returns to the original application
   - Ensures Zaplr properly restores user context

**Expected Output:**
```
📱 Initial app: com.apple.Safari
⌨️  Step 1: Simulating trigger hotkey (CMD+Shift+Option+Control+F)
✅ Overlay is visible
⌨️  Step 2: Simulating CMD+comma to open preferences
✅ Preferences are visible, overlay is hidden
⌨️  Step 3: Simulating CMD+W to close preferences
✅ Preferences are closed
⌨️  Step 4: Verifying focus returned to initial app
✅ Focus returned to: com.apple.Safari
🎉 Complete workflow test PASSED
```

#### `testShortcutsNotInterceptedInPreferences()`

Verifies that keyboard shortcuts are NOT intercepted when preferences are open.

This test specifically validates the fix for the bug where CMD+W would close the background application instead of the preferences window.

**Validates:**
- `KeyboardEventManager.shouldInterceptShortcuts()` returns `false` when preferences are open
- Prevents the bug where shortcuts leak to background apps

#### `testKeyboardEventManagerStateTransitions()`

Unit test for `KeyboardEventManager` state management:

- Tests state transitions: overlay show/hide, preferences open/close
- Verifies `shouldInterceptShortcuts()` logic
- Ensures proper state synchronization

**Does NOT require** running Zaplr or accessibility permissions - pure logic test.

## Troubleshooting

### "Accessibility permissions required"

**Solution:**
1. Open System Settings → Privacy & Security → Accessibility
2. Click the lock icon and authenticate
3. Click "+" and add Xcode
4. Re-run the test

### "Zaplr should not be focused initially"

**Solution:**
1. Focus a different application (Safari, TextEdit, etc.)
2. Re-run the test while keeping that app focused

### Tests fail with "Cannot verify state directly"

**Cause:** Tests are running as a separate process without access to Zaplr's AppDelegate.

**Solution:**
- This is expected for command-line test runs
- Tests will still simulate keyboard events
- Manually verify the workflow when running from command line
- For full automation, run from Xcode (in-app testing)

### Overlay doesn't appear when hotkey is pressed

**Possible causes:**
1. Zaplr is not running in the background
2. Hotkey might have changed (default: CMD+Shift+Option+Control+F)
3. Another app might be intercepting the hotkey

**Debug:**
```bash
# Check if Zaplr is running
ps aux | grep Zaplr

# Check hotkey settings
defaults read com.zaplr.Zaplr triggerHotkeyKeyCode
defaults read com.zaplr.Zaplr triggerHotkeyModifiers
```

### CMD+comma doesn't open preferences

**Possible causes:**
1. CGEventTap might not be enabled (requires Accessibility permissions)
2. macOS might be routing CMD+comma to another app

**Debug:**
```bash
# Check recent logs
tail -100 /tmp/zaplr-debug.log | grep "CMD+comma"

# Should see:
# [timestamp] 🔔 CGEventTap intercepted CMD+comma (keyCode 46)!
# [timestamp]    → Calling onPreferencesPressed
# [timestamp] ⚙️ Preferences hotkey pressed (from CGEventTap)
```

## Writing New Tests

### Adding a Unit Test

1. Create a new test class inheriting from `XCTestCase`
2. Add test methods prefixed with `test`
3. Use XCTest assertions (`XCTAssertTrue`, `XCTAssertEqual`, etc.)
4. Add the file to the Xcode project

### Adding an Integration Test

1. Follow unit test structure
2. Add setup requirements in test comments
3. Use `Thread.sleep()` for timing-dependent operations
4. Use `waitFor()` helper for async state changes
5. Document expected behavior and failure modes

## Continuous Integration

For CI/CD pipelines, keyboard workflow tests need special consideration:

1. **Headless Environments:** Cannot run GUI-based tests
2. **Accessibility Permissions:** Hard to grant programmatically
3. **Timing Issues:** CI machines may be slower

**Recommendation:**
- Run unit tests (`testKeyboardEventManagerStateTransitions`) in CI
- Run integration tests manually or in dedicated test environments
- Use tags to separate unit vs integration tests

## Test Coverage

Current test coverage focuses on:
- ✅ Keyboard event state management (KeyboardEventManager)
- ✅ Complete keyboard workflow (trigger → preferences → close → focus)
- ✅ Shortcut interception blocking when preferences are open
- ⏳ Accessibility extraction (existing tests)
- ⏳ Fuzzy matching (existing tests)
- ⏳ Hotkey registration (existing tests)

Future test areas:
- [ ] Overlay element extraction and filtering
- [ ] Spatial navigation
- [ ] Multi-monitor support
- [ ] Keyboard layout variations (QWERTY vs AZERTY)
- [ ] Performance benchmarks
