# ZAPLR v0.1 Automated Test Infrastructure

**Fully automated end-to-end testing** using CGEvent-based UI automation and Write-Ahead Log (WAL) verification.

## Quick Start

```bash
# 1. Set test mode globally (macOS requirement for GUI apps)
launchctl setenv ZAPLR_TEST_MODE 1

# 2. Build and install ZAPLR
cd /Users/rbaumier/www/zaplr
xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR -configuration Debug build
cp -R ~/Library/Developer/Xcode/DerivedData/ZAPLR-*/Build/Products/Debug/ZAPLR.app /Applications/

# 3. Run automated tests
cd Tests
swift TestRunner.swift scenarios/basic_flow.scenario

# 4. Clean up (optional)
launchctl unsetenv ZAPLR_TEST_MODE
```

## What This Does

The test infrastructure provides **zero-touch automated testing**:

1. Launches ZAPLR in test mode (event logging enabled)
2. Simulates user actions via CGEvent automation
3. Captures all events to `/tmp/zaplr-events.jsonl`
4. Verifies behavior matches expected scenario
5. Reports pass/fail

**No manual intervention required after setup!**

## Architecture

```
┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│ TestRunner   │─────>│  ZAPLR.app   │─────>│ Event Log    │
│ (CGEvent)    │      │  (test mode) │      │ (WAL)        │
└──────────────┘      └──────────────┘      └──────────────┘
       │                     │                      │
       │ 1. Simulate        │                      │
       │    hotkey, keys    │ 2. Log all events   │
       │                     │                      │
       │ 3. Read & verify   │                      │
       └────────────────────────────────────────────┘
```

## Components

###  Core Event Logging
- **ZAPLR/Core/TestEvent.swift** - 12 event types
- **ZAPLR/Core/EventLogger.swift** - Thread-safe WAL writer
- Integrated into: ZAPLRApp.swift, OverlayWindow.swift, AccessibilityExtractor.swift

### Automation Engine
- **Tests/ActionExecutor.swift** - CGEvent-based UI automation
- **Tests/TestRunner.swift** - Test orchestration
- **Tests/test.sh** - Shell wrapper

### Scenario System
- **Tests/Scenario.swift** - Data structures
- **Tests/ScenarioParser.swift** - Parse .scenario files
- **Tests/WALComparator.swift** - Verify events vs expectations

### Test Scenarios
- `basic_flow.scenario` - Open, search, select workflow
- `spatial_navigation.scenario` - Arrow key navigation
- `rescan.scenario` - Cmd+R rescan functionality
- `escape_close.scenario` - Escape to close overlay

## Event Types Logged

1. `app_launched` - App started
2. `hotkey_pressed` - Global hotkey activated
3. `overlay_shown` - Overlay appeared (app, element count)
4. `search_query_changed` - Search typed (query, results)
5. `spatial_navigation` - Arrow navigation (direction, indices)
6. `element_selected` - Element clicked (title, type, frame)
7. `overlay_hidden` - Overlay dismissed (reason)
8. `rescan_requested` - Cmd+R pressed
9. `extraction_started` - Extracting elements
10. `extraction_completed` - Extraction done (count, duration)
11. `extraction_failed` - Extraction error
12. `performance_metric` - Performance measurement

## Scenario File Format

Simple text format for defining test scenarios:

```
name: Test Name
description: What this test verifies

# Actions
wait 1.0
hotkey
type search text
press Return
verify_overlay_shown
```

### Available Actions

**Execution:**
- `wait <seconds>` - Delay
- `hotkey` - Press Cmd+Alt+Ctrl+Shift+F
- `type <text>` - Type search query
- `press <key>` - Return, Escape, Up, Down, Left, Right, Cmd+R

**Verification:**
- `verify_overlay_shown [count]` - Verify overlay visible
- `verify_overlay_hidden` - Verify overlay closed
- `verify_element_count <count>` - Verify extraction count
- `verify_results <count>` - Verify search results

## Prerequisites

### 1. Accessibility Permissions

Grant your terminal accessibility permissions:

1. Open: **System Settings → Privacy & Security → Accessibility**
2. Click the lock to unlock
3. Add **Terminal.app** (or iTerm, VS Code Terminal, etc.)
4. Enable the checkbox
5. Restart your terminal

### 2. Enable Test Mode

macOS GUI apps don't inherit shell environment variables, so set it globally:

```bash
launchctl setenv ZAPLR_TEST_MODE 1
```

To disable after testing:

```bash
launchctl unsetenv ZAPLR_TEST_MODE
```

**Why this is needed:** The `EventLogger` checks `ProcessInfo.processInfo.environment["ZAPLR_TEST_MODE"]` to enable logging. GUI apps launched via `open` or Finder don't get shell variables, so we use `launchctl setenv` to set it in the user's launchd environment.

### 3. Build and Install ZAPLR

```bash
cd /Users/rbaumier/www/zaplr
xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR -configuration Debug build
cp -R ~/Library/Developer/Xcode/DerivedData/ZAPLR-*/Build/Products/Debug/ZAPLR.app /Applications/
```

## Usage

### Run a Single Test

```bash
cd Tests
swift TestRunner.swift scenarios/basic_flow.scenario
```

### Run All Tests

```bash
cd Tests
for scenario in scenarios/*.scenario; do
    echo "Testing: $scenario"
    swift TestRunner.swift "$scenario" || echo "FAILED"
done
```

### Manual Mode (Debugging)

If you want to manually perform actions and just verify events:

```bash
cd Tests
./test.sh scenarios/basic_flow.scenario --manual
```

## How It Works

### 1. CGEvent Automation

Uses macOS Core Graphics Events API to simulate user input:

- **Hotkey**: CGEventCreateKeyboardEvent with Cmd+Alt+Ctrl+Shift modifiers
- **Typing**: Unicode string injection character-by-character
- **Keys**: Virtual key codes for Return (36), Escape (53), arrows (123-126)
- **Timing**: Configurable delays between actions (50-300ms)

### 2. Write-Ahead Log Pattern

All significant events are logged to `/tmp/zaplr-events.jsonl` in JSON Lines format:

```json
{"event":"hotkey_pressed","timestamp":"2025-10-20T12:00:00Z","session_id":"..."}
{"event":"overlay_shown","target_app":"com.apple.finder","elements_count":42,...}
{"event":"search_query_changed","query":"Documents","results_count":1,...}
```

### 3. Event Verification

After test execution, `WALComparator` reads the log and verifies:
- Expected events occurred
- Event data matches expectations (counts, values)
- Events occurred in correct order

## Example: Basic Flow Test

**Scenario** (`scenarios/basic_flow.scenario`):
```
name: Basic Flow
description: Tests basic workflow

wait 1.0
hotkey
wait 0.5
verify_overlay_shown
type Documents
wait 0.2
verify_results 1
press Return
wait 0.3
verify_overlay_hidden
```

**Expected Events:**
1. `hotkey_pressed`
2. `overlay_shown` with `elements_count > 0`
3. `search_query_changed` with `query="Documents"` and `results_count=1`
4. `element_selected`
5. `overlay_hidden`

**Automated Test Execution:**
```bash
swift TestRunner.swift scenarios/basic_flow.scenario
```

## Troubleshooting

### No events logged

**Problem:** `/tmp/zaplr-events.jsonl` is empty or doesn't exist

**Solution:**
1. Verify test mode is set: `launchctl getenv ZAPLR_TEST_MODE` (should output `1`)
2. If not set: `launchctl setenv ZAPLR_TEST_MODE 1`
3. Restart ZAPLR
4. Check EventLogger.swift:30 integration is correct

### Accessibility permission denied

**Problem:** Test fails with "Accessibility permission required"

**Solution:**
1. Open System Settings → Privacy & Security → Accessibility
2. Add your terminal app
3. Restart terminal and re-run test

### Build errors

**Problem:** Compiler can't find TestEvent or EventLogger

**Solution:**
```bash
# Add files to Xcode project
python3 add_files_to_xcode.py

# Rebuild
xcodebuild -project ZAPLR.xcodeproj -scheme ZAPLR clean build
```

### Tests are slow

**Problem:** Tests take too long

**Solution:** Reduce wait times in scenario files. Current defaults are conservative:
- After hotkey: 0.5s
- After typing: 0.2s
- After key press: 0.3s

Can be reduced to 0.1-0.2s for faster execution.

## Extending the Test Suite

### Add a New Scenario

1. Create `scenarios/my_test.scenario`:
```
name: My Test
description: What it tests

hotkey
type query
press Return
verify_overlay_hidden
```

2. Run it:
```bash
swift TestRunner.swift scenarios/my_test.scenario
```

### Add a New Event Type

1. Add to `TestEvent.swift`:
```swift
case myNewEvent(data: String)
```

2. Add to `toJSON()` method:
```swift
case .myNewEvent(let data):
    json["event"] = "my_new_event"
    json["data"] = data
```

3. Log it in your code:
```swift
EventLogger.shared.log(.myNewEvent(data: "value"))
```

4. Add verification to `WALComparator.swift` if needed

### Add a New Action Type

1. Add to `Action` enum in `Scenario.swift`:
```swift
case myAction(param: String)
```

2. Add parser in `ScenarioParser.swift`:
```swift
case "myaction":
    return .myAction(param: parts[1])
```

3. Add executor in `ActionExecutor.swift`:
```swift
case .myAction(let param):
    // Implementation
```

## Technical Details

### Thread Safety

EventLogger uses a serial DispatchQueue (`com.zaplr.eventlogger`) to ensure thread-safe writes to the WAL file.

### Session Tracking

Each test run gets a unique session ID (UUID) to correlate events across the log file.

### File Format

Events use JSON Lines format (`.jsonl`) - one JSON object per line:
- Easy to append (no array wrapper)
- Stream-processable
- grep-able
- Compatible with jq

### Performance

- Event logging overhead: <1ms per event
- CGEvent simulation: 50-100ms per action
- Full test execution: 2-5 seconds per scenario

## Future Enhancements

- **Screenshot capture** on test failure
- **Video recording** of test execution
- **Performance regression** detection
- **Parallel test execution**
- **CI/CD integration** (GitHub Actions, Jenkins)
- **Coverage tracking** for event types
- **Flaky test detection** and retry logic

## License

Part of ZAPLR v0.1 internal testing infrastructure.
