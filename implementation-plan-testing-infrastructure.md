# Implementation Plan: Automated Testing Infrastructure for Zaplr

## Overview

This plan details the implementation of a comprehensive automated testing infrastructure with two complementary approaches:
1. **Log-based Integration Tests** - Fast, parallel, non-invasive
2. **UI-based E2E Tests** - Complete user experience validation

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        Zaplr App                            │
│  ┌────────────────────────────────────────────────────┐   │
│  │  Launch Detection                                   │   │
│  │  - ProcessInfo.arguments.contains("-isTesting")    │   │
│  │  - ProcessInfo.arguments.contains("-testLogPath")  │   │
│  └────────────────────────────────────────────────────┘   │
│                          │                                  │
│                          ▼                                  │
│  ┌────────────────────────────────────────────────────┐   │
│  │  AppDelegate / ZaplrApp                             │   │
│  │  - Injects ActionLogger if test mode               │   │
│  │  - Creates TestableOverlayController               │   │
│  └────────────────────────────────────────────────────┘   │
│                          │                                  │
│                          ▼                                  │
│  ┌────────────────────────────────────────────────────┐   │
│  │  ActionLogger (Test Mode Only)                      │   │
│  │  - Logs actions to specified file                  │   │
│  │  - Thread-safe, timestamped                        │   │
│  └────────────────────────────────────────────────────┘   │
│                                                             │
│  ┌────────────────────────────────────────────────────┐   │
│  │  OverlayWindowController                            │   │
│  │  - Normal mode: Real UI actions                    │   │
│  │  - Test mode: Logs actions via ActionLogger        │   │
│  └────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────┐
│                         Tests                               │
│  ┌────────────────────────────────────────────────────┐   │
│  │  Log-based Tests (Fast)                            │   │
│  │  - Launch with: -isTesting -testLogPath=<uuid>    │   │
│  │  - Simulate keyboard events                        │   │
│  │  - Read and validate log file                     │   │
│  │  - Parallel execution safe                        │   │
│  └────────────────────────────────────────────────────┘   │
│                                                             │
│  ┌────────────────────────────────────────────────────┐   │
│  │  UI-based Tests (Comprehensive)                    │   │
│  │  - Launch XCUIApplication normally                 │   │
│  │  - Simulate real keyboard input                    │   │
│  │  - Validate UI state with accessibility           │   │
│  │  - Uses @Test and #expect (modern Swift)          │   │
│  └────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
```

## Implementation Tasks

### Phase 1: Core Testing Infrastructure

#### Task 1.1: Create ActionLogger Class
**File**: `Zaplr/Core/Testing/ActionLogger.swift` (NEW)

**Purpose**: Thread-safe logging of test actions to file

**Implementation**:
```swift
import Foundation

/// Logs actions during test mode for validation
/// Thread-safe, writes to specified log file
final class ActionLogger {
    private let logFileURL: URL
    private let queue = DispatchQueue(label: "com.zaplr.actionlogger", qos: .userInitiated)
    private var fileHandle: FileHandle?

    init(logPath: String) {
        self.logFileURL = URL(fileURLWithPath: logPath)
        setupLogFile()
    }

    private func setupLogFile() {
        // Create file if doesn't exist
        // Open file handle for appending
    }

    func log(_ action: String) {
        // Thread-safe write with timestamp
        // Format: [timestamp] ACTION: <action>
    }

    deinit {
        // Close file handle
    }
}
```

**Acceptance Criteria**:
- Creates log file at specified path
- Thread-safe writes (multiple simultaneous calls)
- Timestamp format: ISO8601 for parsing
- Each action on separate line
- Flushes immediately (no buffering)

---

#### Task 1.2: Detect Test Mode in App Launch
**File**: `Zaplr/ZaplrApp.swift` (MODIFY)

**Changes**:
```swift
@main
struct ZaplrApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    init() {
        // Detect test mode
        let isTestMode = ProcessInfo.processInfo.arguments.contains("-isTesting")
        let testLogPath = ProcessInfo.processInfo.environment["TEST_LOG_PATH"]

        if isTestMode, let logPath = testLogPath {
            // Create and inject ActionLogger
            let logger = ActionLogger(logPath: logPath)
            TestingEnvironment.shared.configure(logger: logger)
        }
    }

    var body: some Scene { ... }
}
```

**New File**: `Zaplr/Core/Testing/TestingEnvironment.swift`
```swift
/// Singleton to hold testing dependencies
final class TestingEnvironment {
    static let shared = TestingEnvironment()

    private(set) var isTestMode: Bool = false
    private(set) var actionLogger: ActionLogger?

    func configure(logger: ActionLogger) {
        self.isTestMode = true
        self.actionLogger = logger
    }
}
```

**Acceptance Criteria**:
- Detects `-isTesting` argument
- Reads `TEST_LOG_PATH` environment variable
- Creates ActionLogger only in test mode
- Normal operation unaffected when not testing

---

#### Task 1.3: Make OverlayController Testable
**File**: `Zaplr/UI/OverlayWindow.swift` (MODIFY)

**Changes in Key Methods**:

```swift
// In OverlayWindowController
func show(targetApp: NSRunningApplication? = nil) {
    // Check test mode
    if TestingEnvironment.shared.isTestMode {
        TestingEnvironment.shared.actionLogger?.log("OVERLAY_SHOW: \(targetApp?.bundleIdentifier ?? "nil")")
        // Set state but don't show actual window
        isVisible = true
        KeyboardEventManager.shared.setOverlayVisible(true)
        return
    }

    // Normal implementation...
}

func hide() {
    if TestingEnvironment.shared.isTestMode {
        TestingEnvironment.shared.actionLogger?.log("OVERLAY_HIDE")
        isVisible = false
        KeyboardEventManager.shared.setOverlayVisible(false)
        return
    }

    // Normal implementation...
}
```

**Methods to Make Testable**:
1. `show()` - Log "OVERLAY_SHOW"
2. `hide()` - Log "OVERLAY_HIDE"
3. `selectElement(at:)` - Log "SELECT_ELEMENT: <index>"
4. `clickElement()` - Log "CLICK_ELEMENT: <identifier>"

**Acceptance Criteria**:
- Test mode bypasses UI operations
- State still updates (isVisible, selectedIndex, etc.)
- All user-visible actions logged
- KeyboardEventManager state synced

---

#### Task 1.4: Make AppDelegate Actions Testable
**File**: `Zaplr/ZaplrApp.swift` (MODIFY AppDelegate)

**Changes**:
```swift
class AppDelegate: NSObject, NSApplicationDelegate {
    private func showOverlay(targetApp: NSRunningApplication?) {
        if TestingEnvironment.shared.isTestMode {
            TestingEnvironment.shared.actionLogger?.log("TRIGGER_HOTKEY: \(targetApp?.bundleIdentifier ?? "nil")")
            overlayController.show(targetApp: targetApp)
            return
        }

        // Normal implementation...
    }

    @objc func openPreferences() {
        if TestingEnvironment.shared.isTestMode {
            TestingEnvironment.shared.actionLogger?.log("OPEN_PREFERENCES")
            // Update state without showing window
            KeyboardEventManager.shared.setPreferencesOpen(true)
            overlayController.hide()
            return
        }

        // Normal implementation...
    }
}
```

**Actions to Log**:
1. Trigger hotkey → "TRIGGER_HOTKEY"
2. Open preferences → "OPEN_PREFERENCES"
3. Close preferences → "CLOSE_PREFERENCES"
4. Refresh → "REFRESH_SCAN"

**Acceptance Criteria**:
- All keyboard-triggered actions logged
- State management still works (KeyboardEventManager)
- No windows shown in test mode
- Normal mode unaffected

---

### Phase 2: Log-based Integration Tests

#### Task 2.1: Create Log-based Test Infrastructure
**File**: `ZaplrTests/LogBasedIntegrationTests.swift` (NEW)

**Implementation**:
```swift
import XCTest
@testable import Zaplr

final class LogBasedIntegrationTests: XCTestCase {

    /// Helper to launch app in test mode with unique log file
    private func launchInTestMode() -> (process: Process, logPath: String) {
        let logPath = NSTemporaryDirectory() + "zaplr_test_\(UUID().uuidString).log"

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "<path_to_app>")
        process.arguments = ["-isTesting"]
        process.environment = ["TEST_LOG_PATH": logPath]

        try? process.run()

        // Wait for app to initialize
        Thread.sleep(forTimeInterval: 1.0)

        return (process, logPath)
    }

    /// Helper to read log file
    private func readLog(at path: String) -> [String] {
        guard let content = try? String(contentsOfFile: path) else {
            return []
        }
        return content.components(separatedBy: .newlines)
            .filter { !$0.isEmpty }
    }

    /// Helper to simulate keyboard event
    private func simulateKeyPress(keyCode: CGKeyCode, flags: CGEventFlags) {
        guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) else {
            return
        }
        keyDown.flags = flags

        guard let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else {
            return
        }
        keyUp.flags = flags

        keyDown.post(tap: .cghidEventTap)
        Thread.sleep(forTimeInterval: 0.05)
        keyUp.post(tap: .cghidEventTap)
        Thread.sleep(forTimeInterval: 0.2)
    }
}
```

**Acceptance Criteria**:
- Creates unique log file per test
- Launches app with test arguments
- Cleans up processes and files after test
- Thread-safe (parallel test execution)

---

#### Task 2.2: Implement Complete Workflow Test (Log-based)
**File**: `ZaplrTests/LogBasedIntegrationTests.swift` (CONTINUE)

**Test Method**:
```swift
func testCompleteKeyboardWorkflow_LogBased() throws {
    // ARRANGE
    let (process, logPath) = launchInTestMode()
    defer {
        process.terminate()
        try? FileManager.default.removeItem(atPath: logPath)
    }

    // ACT
    // 1. Trigger hotkey (CMD+Shift+Option+Control+F)
    simulateKeyPress(keyCode: 3, flags: [.maskCommand, .maskShift, .maskAlternate, .maskControl])

    // 2. CMD+comma
    simulateKeyPress(keyCode: 43, flags: .maskCommand)

    // 3. CMD+W
    simulateKeyPress(keyCode: 13, flags: .maskCommand)

    // Wait for all actions to complete
    Thread.sleep(forTimeInterval: 1.0)

    // ASSERT
    let logLines = readLog(at: logPath)

    // Verify sequence
    XCTAssertTrue(logLines.contains { $0.contains("TRIGGER_HOTKEY") })
    XCTAssertTrue(logLines.contains { $0.contains("OVERLAY_SHOW") })
    XCTAssertTrue(logLines.contains { $0.contains("OPEN_PREFERENCES") })
    XCTAssertTrue(logLines.contains { $0.contains("OVERLAY_HIDE") })
    XCTAssertTrue(logLines.contains { $0.contains("CLOSE_PREFERENCES") })

    // Verify order
    let triggerIndex = logLines.firstIndex { $0.contains("TRIGGER_HOTKEY") }!
    let prefsIndex = logLines.firstIndex { $0.contains("OPEN_PREFERENCES") }!
    let closeIndex = logLines.firstIndex { $0.contains("CLOSE_PREFERENCES") }!

    XCTAssertLessThan(triggerIndex, prefsIndex, "Trigger should come before preferences")
    XCTAssertLessThan(prefsIndex, closeIndex, "Open preferences should come before close")
}
```

**Additional Tests**:
```swift
func testShortcutNotInterceptedInPreferences_LogBased() throws {
    // Launch, open preferences, verify CMD+W doesn't leak to background app
}

func testOverlayNavigation_LogBased() throws {
    // Test arrow keys, CMD+numbers, etc.
}
```

**Acceptance Criteria**:
- Tests run in < 5 seconds
- Can run in parallel (unique log files)
- Validates action sequence and order
- Clean teardown (no orphan processes/files)

---

### Phase 3: UI-based E2E Tests

#### Task 3.1: Create UI Test Target
**Action**: Add new UI test target to Xcode project

**Configuration**:
- Target name: `ZaplrUITests`
- Test host: Zaplr.app
- Enable Swift Testing (modern @Test syntax)

**Files to Create**:
- `ZaplrUITests/ZaplrUITests.swift`
- `ZaplrUITests/TestHelpers.swift`

---

#### Task 3.2: Add Accessibility Identifiers
**Files to Modify**:
- `Zaplr/UI/OverlayWindow.swift`
- `Zaplr/UI/SearchView.swift`
- `Zaplr/UI/PreferencesWindow.swift`

**Changes**:
```swift
// In OverlayWindow
window.accessibilityIdentifier = "overlay_window"

// In SearchView
TextField(...)
    .accessibilityIdentifier("search_field")

// For each result element
Text(result.title)
    .accessibilityIdentifier("result_\(index)")
```

**Identifiers to Add**:
1. `"overlay_window"` - Main overlay
2. `"search_field"` - Search text field
3. `"result_0"`, `"result_1"`, ... - Result items
4. `"preferences_window"` - Preferences window
5. `"preferences_close_button"` - Close button

**Acceptance Criteria**:
- All interactive elements have IDs
- IDs are stable (not based on dynamic content)
- Can be queried from XCUITest

---

#### Task 3.3: Implement UI-based Workflow Test
**File**: `ZaplrUITests/KeyboardWorkflowUITests.swift` (NEW)

**Implementation**:
```swift
import XCTest
import Testing

@Suite("Keyboard Workflow E2E Tests")
struct KeyboardWorkflowUITests {

    @Test("Complete keyboard workflow")
    func completeKeyboardWorkflow() async throws {
        // ARRANGE
        let app = XCUIApplication()
        app.launch()

        // Wait for app to be ready
        try await Task.sleep(for: .seconds(1))

        // ACT & ASSERT
        // 1. Trigger hotkey - overlay should appear
        app.typeKey("f", modifierFlags: [.command, .shift, .option, .control])

        let overlay = app.windows["overlay_window"]
        #expect(overlay.waitForExistence(timeout: 2.0))
        #expect(overlay.isHittable)

        // 2. CMD+comma - preferences should open
        app.typeKey(",", modifierFlags: .command)

        let preferences = app.windows["preferences_window"]
        #expect(preferences.waitForExistence(timeout: 2.0))
        #expect(!overlay.exists, "Overlay should be hidden")

        // 3. CMD+W - preferences should close
        app.typeKey("w", modifierFlags: .command)

        try await Task.sleep(for: .milliseconds(500))
        #expect(!preferences.exists, "Preferences should be closed")
    }

    @Test("Search field receives focus")
    func searchFieldFocus() async throws {
        let app = XCUIApplication()
        app.launch()

        // Trigger overlay
        app.typeKey("f", modifierFlags: [.command, .shift, .option, .control])

        let searchField = app.textFields["search_field"]
        #expect(searchField.waitForExistence(timeout: 2.0))
        #expect(searchField.hasFocus)
    }

    @Test("Arrow keys navigate results")
    func arrowKeyNavigation() async throws {
        let app = XCUIApplication()
        app.launch()

        // Trigger overlay
        app.typeKey("f", modifierFlags: [.command, .shift, .option, .control])

        // Wait for results
        let firstResult = app.staticTexts["result_0"]
        #expect(firstResult.waitForExistence(timeout: 2.0))

        // Press down arrow
        app.typeKey(.downArrow, modifierFlags: [])

        // Second result should be selected (verify via UI state)
        let secondResult = app.staticTexts["result_1"]
        #expect(secondResult.hasFocus)
    }
}
```

**Acceptance Criteria**:
- Uses modern Swift Testing (@Test, #expect)
- Tests run against real app
- Validates actual UI state
- Comprehensive coverage of user workflows

---

### Phase 4: Test Execution & CI Integration

#### Task 4.1: Create Test Running Scripts

**File**: `scripts/run-tests.sh` (NEW)
```bash
#!/bin/bash

# Run log-based tests (fast)
echo "Running log-based integration tests..."
xcodebuild test \
  -scheme Zaplr \
  -only-testing:ZaplrTests/LogBasedIntegrationTests \
  -parallel-testing-enabled YES

# Run UI tests (slower, sequential)
echo "Running UI E2E tests..."
xcodebuild test \
  -scheme Zaplr \
  -only-testing:ZaplrUITests \
  -parallel-testing-enabled NO
```

**Acceptance Criteria**:
- Runs log-based tests in parallel
- Runs UI tests sequentially
- Exit code reflects test results
- Works in CI environment

---

#### Task 4.2: Add CI Configuration

**File**: `.github/workflows/tests.yml` (NEW if using GitHub Actions)
```yaml
name: Tests

on: [push, pull_request]

jobs:
  test:
    runs-on: macos-latest

    steps:
      - uses: actions/checkout@v3

      - name: Run Log-based Tests
        run: ./scripts/run-tests.sh

      - name: Upload Test Logs
        if: failure()
        uses: actions/upload-artifact@v3
        with:
          name: test-logs
          path: /tmp/zaplr_test_*.log
```

**Acceptance Criteria**:
- Runs on every push/PR
- Uploads logs on failure
- Fast feedback (<5 min for log tests)

---

## File Structure

```
Zaplr/
├── Core/
│   ├── Testing/
│   │   ├── ActionLogger.swift          (NEW - Phase 1.1)
│   │   └── TestingEnvironment.swift    (NEW - Phase 1.2)
│   ├── KeyboardEventManager.swift
│   └── HotkeyManager.swift
├── UI/
│   ├── OverlayWindow.swift             (MODIFY - Phase 1.3, 3.2)
│   ├── SearchView.swift                (MODIFY - Phase 3.2)
│   └── PreferencesWindow.swift         (MODIFY - Phase 3.2)
└── ZaplrApp.swift                       (MODIFY - Phase 1.2, 1.4)

ZaplrTests/
├── LogBasedIntegrationTests.swift      (NEW - Phase 2.1, 2.2)
├── KeyboardEventManagerTests.swift     (EXISTS)
└── TestHelpers.swift                   (NEW - Phase 2.1)

ZaplrUITests/                            (NEW TARGET - Phase 3.1)
├── KeyboardWorkflowUITests.swift       (NEW - Phase 3.3)
└── TestHelpers.swift                   (NEW - Phase 3.1)

scripts/
└── run-tests.sh                        (NEW - Phase 4.1)

.github/workflows/
└── tests.yml                           (NEW - Phase 4.2)
```

## Testing Strategy

### Log-based Tests (Fast - Run Always)
- Complete keyboard workflow
- Shortcut interception blocking
- State transitions
- Navigation patterns
- **Runtime**: <5 seconds
- **Parallelization**: YES
- **CI**: Run on every commit

### UI-based Tests (Comprehensive - Run Less Frequently)
- Visual validation
- Focus management
- Accessibility compliance
- Real keyboard events
- **Runtime**: ~30 seconds
- **Parallelization**: NO
- **CI**: Run on PR/merge to main

## Success Metrics

1. **Coverage**: >80% of keyboard workflow paths tested
2. **Speed**: Log-based tests complete in <5s
3. **Reliability**: <1% flakiness rate
4. **Parallelization**: 4x speedup with parallel log tests
5. **CI Integration**: Tests run automatically on every push

## Risk Mitigation

### Risk: App Crashes in Test Mode
**Mitigation**: Extensive nil-checking, graceful fallbacks

### Risk: Timing Issues
**Mitigation**:
- Use waitForExistence in UI tests
- Explicit delays in log-based tests
- Retry logic for flaky operations

### Risk: Log File Conflicts
**Mitigation**: UUID-based unique file names per test

### Risk: CI Environment Differences
**Mitigation**:
- Test on same macOS version as CI
- Document environment requirements
- Use containerized testing if possible

## Verification Steps

After each phase:

### Phase 1 Verification
```bash
# Launch in test mode manually
/path/to/Zaplr.app/Contents/MacOS/Zaplr -isTesting TEST_LOG_PATH=/tmp/test.log

# Trigger actions manually
# Verify log file contains expected actions
cat /tmp/test.log
```

### Phase 2 Verification
```bash
# Run log-based tests
xcodebuild test -scheme Zaplr -only-testing:ZaplrTests/LogBasedIntegrationTests

# Verify all tests pass
# Verify tests run in parallel
# Verify no orphan processes/files
```

### Phase 3 Verification
```bash
# Run UI tests
xcodebuild test -scheme Zaplr -only-testing:ZaplrUITests

# Verify tests interact with real UI
# Verify accessibility identifiers work
# Verify modern Swift Testing syntax works
```

### Phase 4 Verification
```bash
# Run full test suite
./scripts/run-tests.sh

# Verify CI pipeline runs
# Check test artifacts uploaded on failure
```

## Timeline Estimate

- **Phase 1**: 4-6 hours (Core infrastructure)
- **Phase 2**: 3-4 hours (Log-based tests)
- **Phase 3**: 4-5 hours (UI tests + accessibility)
- **Phase 4**: 2-3 hours (CI integration)

**Total**: 13-18 hours

## Dependencies

- Xcode 15+ (for Swift Testing @Test syntax)
- macOS 14+ (for latest XCTest features)
- Accessibility permissions (for UI tests)
- CI runner with macOS (for automated testing)

## Notes

- This plan focuses on keyboard workflow testing
- Can be extended to cover other features (extraction, rendering, etc.)
- Log-based approach is novel and highly efficient
- UI tests complement with real-world validation
- Both approaches together provide comprehensive coverage
