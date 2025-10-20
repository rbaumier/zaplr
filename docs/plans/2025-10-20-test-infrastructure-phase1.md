# Test Infrastructure Phase 1 Implementation Plan

> **For Claude:** Use `${SUPERPOWERS_SKILLS_ROOT}/skills/collaboration/executing-plans/SKILL.md` to implement this plan task-by-task.

**Goal:** Build the foundational test infrastructure for Zaplr with WAL logging, test runner, comparator, and shell script interface.

**Architecture:** Write-Ahead Log (WAL) in JSON Lines format captures all critical events during app execution. Swift test runner executes scenario files, launches the app with test mode enabled, and compares produced WAL with golden files. Shell script provides simple CLI interface.

**Tech Stack:** Swift, JSON Lines, YAML (for scenarios), bash

---

## Task 1: WAL Event Logger

**Files:**
- Create: `ZAPLR/Testing/EventLogger.swift`
- Create: `ZAPLR/Testing/TestEvent.swift`
- Modify: `ZAPLR.xcodeproj` (add files to project)

### Step 1: Create TestEvent enum

Create `ZAPLR/Testing/TestEvent.swift`:

```swift
import Foundation
import CoreGraphics

/// Events logged to WAL for testing
enum TestEvent {
    case appLaunched
    case appTerminated
    case hotkeyPressed
    case overlayShown(targetApp: String, elementsCount: Int)
    case overlayHidden
    case searchQueryChanged(query: String, resultsCount: Int)
    case selectionChanged(index: Int, title: String, method: String)
    case spatialNavigation(direction: String, fromIndex: Int, toIndex: Int)
    case elementSelected(title: String, clickType: String, frame: CGRect)
    case clickSimulated(x: Int, y: Int, type: String)
    case accessibilityError(error: String)
    case extractionFailed(targetApp: String, reason: String)

    /// Convert event to JSON dictionary
    func toJSON(sessionId: String) -> [String: Any] {
        var json: [String: Any] = [
            "timestamp": ISO8601DateFormatter().string(from: Date()),
            "session_id": sessionId
        ]

        switch self {
        case .appLaunched:
            json["event"] = "app_launched"

        case .appTerminated:
            json["event"] = "app_terminated"

        case .hotkeyPressed:
            json["event"] = "hotkey_pressed"

        case .overlayShown(let targetApp, let elementsCount):
            json["event"] = "overlay_shown"
            json["target_app"] = targetApp
            json["elements_count"] = elementsCount

        case .overlayHidden:
            json["event"] = "overlay_hidden"

        case .searchQueryChanged(let query, let resultsCount):
            json["event"] = "search_query_changed"
            json["query"] = query
            json["results_count"] = resultsCount

        case .selectionChanged(let index, let title, let method):
            json["event"] = "selection_changed"
            json["index"] = index
            json["title"] = title
            json["method"] = method

        case .spatialNavigation(let direction, let fromIndex, let toIndex):
            json["event"] = "spatial_navigation"
            json["direction"] = direction
            json["from_index"] = fromIndex
            json["to_index"] = toIndex

        case .elementSelected(let title, let clickType, let frame):
            json["event"] = "element_selected"
            json["title"] = title
            json["click_type"] = clickType
            json["frame"] = [
                "x": Int(frame.origin.x),
                "y": Int(frame.origin.y),
                "width": Int(frame.width),
                "height": Int(frame.height)
            ]

        case .clickSimulated(let x, let y, let type):
            json["event"] = "click_simulated"
            json["x"] = x
            json["y"] = y
            json["type"] = type

        case .accessibilityError(let error):
            json["event"] = "accessibility_error"
            json["error"] = error

        case .extractionFailed(let targetApp, let reason):
            json["event"] = "extraction_failed"
            json["target_app"] = targetApp
            json["reason"] = reason
        }

        return json
    }
}
```

### Step 2: Create EventLogger singleton

Create `ZAPLR/Testing/EventLogger.swift`:

```swift
import Foundation

/// Singleton logger for test events
class EventLogger {
    static let shared = EventLogger()

    private let fileHandle: FileHandle?
    private let sessionId: String
    private let queue = DispatchQueue(label: "com.zaplr.eventlogger", qos: .utility)
    private let isEnabled: Bool

    private init() {
        // Check if test mode is enabled
        isEnabled = ProcessInfo.processInfo.environment["ZAPLR_TEST_MODE"] == "1"

        guard isEnabled else {
            fileHandle = nil
            sessionId = ""
            return
        }

        // Generate session ID
        sessionId = UUID().uuidString

        // Open log file for writing
        let logPath = "/tmp/zaplr-events.jsonl"

        // Create or truncate file
        FileManager.default.createFile(atPath: logPath, contents: nil)

        fileHandle = FileHandle(forWritingAtPath: logPath)

        if fileHandle == nil {
            print("⚠️ Failed to open event log file at \(logPath)")
        }
    }

    /// Log an event to the WAL
    func log(_ event: TestEvent) {
        guard isEnabled, let fileHandle = fileHandle else { return }

        queue.async {
            let json = event.toJSON(sessionId: self.sessionId)

            guard let jsonData = try? JSONSerialization.data(withJSONObject: json, options: []),
                  var jsonString = String(data: jsonData, encoding: .utf8) else {
                print("⚠️ Failed to serialize event: \(event)")
                return
            }

            // Add newline for JSON Lines format
            jsonString += "\n"

            guard let data = jsonString.data(using: .utf8) else { return }

            fileHandle.write(data)
        }
    }

    deinit {
        fileHandle?.closeFile()
    }
}
```

### Step 3: Add files to Xcode project

Open `ZAPLR.xcodeproj` in Xcode:
1. Right-click on `ZAPLR` group
2. New Group → "Testing"
3. Add `TestEvent.swift` and `EventLogger.swift` to this group
4. Ensure they're included in the ZAPLR target

### Step 4: Test the logger manually

Add temporary test code in `ZAPLRApp.swift` `init`:

```swift
// At the top of init
EventLogger.shared.log(.appLaunched)
```

Run with test mode:
```bash
ZAPLR_TEST_MODE=1 ./build.sh && open /Applications/ZAPLR.app
```

Check log file:
```bash
cat /tmp/zaplr-events.jsonl
```

Expected output: One line of JSON with `app_launched` event

### Step 5: Remove test code and commit

Remove the test line from `ZAPLRApp.swift`.

```bash
git add ZAPLR/Testing/
git commit -m "feat(testing): add WAL event logger infrastructure"
```

---

## Task 2: Integrate Event Logging in App

**Files:**
- Modify: `ZAPLR/ZAPLRApp.swift` (add logging calls)
- Modify: `ZAPLR/UI/OverlayWindow.swift` (add logging calls)
- Modify: `ZAPLR/Core/AccessibilityExtractor.swift` (add logging calls)

### Step 1: Log app lifecycle events

In `ZAPLR/ZAPLRApp.swift`, add at the end of `init()`:

```swift
// Log app launch in test mode
EventLogger.shared.log(.appLaunched)
```

Add in `applicationWillTerminate`:

```swift
func applicationWillTerminate(_ notification: Notification) {
    EventLogger.shared.log(.appTerminated)
}
```

### Step 2: Log hotkey press

In `ZAPLR/ZAPLRApp.swift`, in the hotkey handler (where you call `overlayController.show()`), add before the call:

```swift
EventLogger.shared.log(.hotkeyPressed)
```

### Step 3: Log overlay show/hide

In `ZAPLR/UI/OverlayWindow.swift`, in `show()` method, add after setting `isVisible = true` and after extraction completes:

```swift
// After extraction succeeds (in the Task, after switch result .success)
EventLogger.shared.log(.overlayShown(
    targetApp: targetApp?.bundleIdentifier ?? "unknown",
    elementsCount: elements.count
))
```

In `hide()` method, add at the beginning:

```swift
EventLogger.shared.log(.overlayHidden)
```

### Step 4: Log search query changes

In `ZAPLR/UI/OverlayWindow.swift`, in `updateResults()` method, add at the end:

```swift
EventLogger.shared.log(.searchQueryChanged(
    query: searchQuery,
    resultsCount: results.count
))
```

### Step 5: Log selection changes

In `ZAPLR/UI/OverlayWindow.swift`, in the `$selectedIndex` publisher sink, add:

```swift
$selectedIndex
    .sink { [weak self] index in
        guard let self = self, !self.results.isEmpty, index < self.results.count else { return }

        EventLogger.shared.log(.selectionChanged(
            index: index,
            title: self.results[index].element.title,
            method: "unknown"  // Will be enhanced later with actual method
        ))

        self.updateHighlights()
    }
    .store(in: &cancellables)
```

### Step 6: Log spatial navigation

In `ZAPLR/UI/OverlayWindow.swift`, in `moveSelectionSpatial()` method, add after `selectedIndex = nextIndex`:

```swift
let directionString: String
switch direction {
case .up: directionString = "up"
case .down: directionString = "down"
case .left: directionString = "left"
case .right: directionString = "right"
}

EventLogger.shared.log(.spatialNavigation(
    direction: directionString,
    fromIndex: selectedIndex,
    toIndex: nextIndex
))
```

### Step 7: Log element selection and click

In `ZAPLR/ZAPLRApp.swift`, in `onElementSelected` callback, add at the beginning:

```swift
overlayController.onElementSelected = { [weak self] element, clickType, keepOpen in
    EventLogger.shared.log(.elementSelected(
        title: element.title,
        clickType: clickType.description,  // Assume ClickType has description
        frame: element.frame
    ))

    // ... existing click code

    EventLogger.shared.log(.clickSimulated(
        x: Int(clickPoint.x),
        y: Int(clickPoint.y),
        type: clickType.description
    ))
}
```

### Step 8: Log accessibility errors

In `ZAPLR/Core/AccessibilityExtractor.swift`, where errors are created, add logging:

```swift
// In extractElements, if not trusted:
EventLogger.shared.log(.accessibilityError(error: "not_trusted"))
return .failure(.notTrusted)

// If extraction times out or fails:
EventLogger.shared.log(.extractionFailed(
    targetApp: targetApp?.bundleIdentifier ?? "unknown",
    reason: "timeout"
))
```

### Step 9: Test full logging flow

Run app with test mode:
```bash
rm /tmp/zaplr-events.jsonl  # Clean previous
ZAPLR_TEST_MODE=1 ./build.sh && open /Applications/ZAPLR.app
```

Perform actions:
1. Press hotkey
2. Type "github"
3. Press arrow keys
4. Press Return

Check logs:
```bash
cat /tmp/zaplr-events.jsonl | jq .
```

Expected: Sequence of events in JSON format

### Step 10: Commit

```bash
git add ZAPLR/ZAPLRApp.swift ZAPLR/UI/OverlayWindow.swift ZAPLR/Core/AccessibilityExtractor.swift
git commit -m "feat(testing): integrate event logging throughout app"
```

---

## Task 3: Test Runner - Scenario Parser

**Files:**
- Create: `Tests/ScenarioParser.swift`
- Create: `Tests/Scenario.swift`
- Create: `Tests/Scenarios/test_basic.scenario` (for testing parser)

### Step 1: Define Scenario models

Create `Tests/Scenario.swift`:

```swift
import Foundation

struct Scenario: Codable {
    let name: String
    let targetApp: String?
    let timeout: Int
    let steps: [ScenarioStep]

    enum CodingKeys: String, CodingKey {
        case name
        case targetApp = "target_app"
        case timeout
        case steps
    }
}

struct ScenarioStep: Codable {
    let action: String
    let duration: Double?
    let event: String?
    let timeout: Double?
    let keys: String?
    let text: String?
    let key: String?
    let x: Int?
    let y: Int?
}
```

### Step 2: Create ScenarioParser

Create `Tests/ScenarioParser.swift`:

```swift
import Foundation
import Yams  // Will need to add dependency

class ScenarioParser {
    enum ParseError: Error {
        case fileNotFound(String)
        case invalidYAML(String)
        case invalidStructure(String)
    }

    static func parse(file: String) throws -> Scenario {
        let fileURL = URL(fileURLWithPath: file)

        guard FileManager.default.fileExists(atPath: file) else {
            throw ParseError.fileNotFound(file)
        }

        let yamlString = try String(contentsOf: fileURL, encoding: .utf8)

        let decoder = YAMLDecoder()
        do {
            let scenario = try decoder.decode(Scenario.self, from: yamlString)
            return scenario
        } catch {
            throw ParseError.invalidYAML(error.localizedDescription)
        }
    }
}
```

### Step 3: Add Yams dependency

Add Yams package to project via Swift Package Manager:
1. In Xcode, File → Add Packages
2. Search for `https://github.com/jpsim/Yams`
3. Add to project

Or add to `Package.swift` if exists:

```swift
dependencies: [
    .package(url: "https://github.com/jpsim/Yams.git", from: "5.0.0")
]
```

### Step 4: Create test scenario file

Create `Tests/Scenarios/test_basic.scenario`:

```yaml
name: "Test scenario for parser"
target_app: "Helium"
timeout: 10

steps:
  - action: launch_app

  - action: wait
    duration: 2.0

  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"

  - action: type
    text: "test"
```

### Step 5: Test the parser

Create simple test runner `Tests/test_parser.swift`:

```swift
import Foundation

let scenarioPath = "Tests/Scenarios/test_basic.scenario"

do {
    let scenario = try ScenarioParser.parse(file: scenarioPath)
    print("✅ Parsed scenario: \(scenario.name)")
    print("   Steps: \(scenario.steps.count)")
    for (i, step) in scenario.steps.enumerated() {
        print("   \(i + 1). \(step.action)")
    }
} catch {
    print("❌ Parse failed: \(error)")
}
```

Run:
```bash
swift Tests/test_parser.swift
```

Expected output:
```
✅ Parsed scenario: Test scenario for parser
   Steps: 4
   1. launch_app
   2. wait
   3. hotkey
   4. type
```

### Step 6: Commit

```bash
git add Tests/Scenario.swift Tests/ScenarioParser.swift Tests/Scenarios/
git commit -m "feat(testing): add scenario parser with YAML support"
```

---

## Task 4: Test Runner - Action Executor

**Files:**
- Create: `Tests/ActionExecutor.swift`
- Modify: `Tests/test_parser.swift` (enhance to test executor)

### Step 1: Create ActionExecutor

Create `Tests/ActionExecutor.swift`:

```swift
import Foundation
import CoreGraphics
import ApplicationServices

class ActionExecutor {
    enum ExecutionError: Error {
        case unsupportedAction(String)
        case actionFailed(String)
        case timeout(String)
    }

    private var appProcess: Process?

    /// Execute a scenario step
    func execute(_ step: ScenarioStep) throws {
        print("   Executing: \(step.action)")

        switch step.action {
        case "launch_app":
            try launchApp()

        case "quit_app":
            try quitApp()

        case "wait":
            guard let duration = step.duration else {
                throw ExecutionError.actionFailed("wait requires duration")
            }
            Thread.sleep(forTimeInterval: duration)

        case "wait_for_event":
            guard let event = step.event else {
                throw ExecutionError.actionFailed("wait_for_event requires event")
            }
            let timeout = step.timeout ?? 5.0
            try waitForEvent(event, timeout: timeout)

        case "hotkey":
            guard let keys = step.keys else {
                throw ExecutionError.actionFailed("hotkey requires keys")
            }
            try pressHotkey(keys)

        case "type":
            guard let text = step.text else {
                throw ExecutionError.actionFailed("type requires text")
            }
            try typeText(text)

        case "key":
            guard let key = step.key else {
                throw ExecutionError.actionFailed("key requires key")
            }
            try pressKey(key)

        case "mouse_click":
            guard let x = step.x, let y = step.y else {
                throw ExecutionError.actionFailed("mouse_click requires x and y")
            }
            try clickMouse(x: x, y: y)

        default:
            throw ExecutionError.unsupportedAction(step.action)
        }
    }

    private func launchApp() throws {
        let appPath = "/Applications/ZAPLR.app"

        appProcess = Process()
        appProcess?.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        appProcess?.arguments = [appPath]

        // Set test mode environment
        var environment = ProcessInfo.processInfo.environment
        environment["ZAPLR_TEST_MODE"] = "1"
        appProcess?.environment = environment

        try appProcess?.run()

        // Wait for app to launch
        Thread.sleep(forTimeInterval: 1.0)
    }

    private func quitApp() throws {
        appProcess?.terminate()
        appProcess?.waitUntilExit()
        appProcess = nil
    }

    private func waitForEvent(_ eventName: String, timeout: Double) throws {
        let logPath = "/tmp/zaplr-events.jsonl"
        let startTime = Date()

        while Date().timeIntervalSince(startTime) < timeout {
            guard let logContent = try? String(contentsOfFile: logPath) else {
                Thread.sleep(forTimeInterval: 0.1)
                continue
            }

            let lines = logContent.components(separatedBy: "\n")
            for line in lines {
                guard let data = line.data(using: .utf8),
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let event = json["event"] as? String else {
                    continue
                }

                if event == eventName {
                    print("      ✓ Event '\(eventName)' found")
                    return
                }
            }

            Thread.sleep(forTimeInterval: 0.1)
        }

        throw ExecutionError.timeout("Event '\(eventName)' not found within \(timeout)s")
    }

    private func pressHotkey(_ keys: String) throws {
        // Parse modifier+key string (e.g. "cmd+alt+ctrl+shift+f")
        let parts = keys.split(separator: "+").map(String.init)

        var flags = CGEventFlags()
        var keyCode: CGKeyCode = 0

        for part in parts {
            switch part {
            case "cmd", "command":
                flags.insert(.maskCommand)
            case "alt", "option":
                flags.insert(.maskAlternate)
            case "ctrl", "control":
                flags.insert(.maskControl)
            case "shift":
                flags.insert(.maskShift)
            default:
                // Assume it's the key
                keyCode = keyCodeForChar(part)
            }
        }

        // Post key down event
        if let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) {
            keyDown.flags = flags
            keyDown.post(tap: .cghidEventTap)
        }

        Thread.sleep(forTimeInterval: 0.05)

        // Post key up event
        if let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) {
            keyUp.flags = flags
            keyUp.post(tap: .cghidEventTap)
        }

        Thread.sleep(forTimeInterval: 0.1)
    }

    private func typeText(_ text: String) throws {
        for char in text {
            let keyCode = keyCodeForChar(String(char))

            if let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) {
                keyDown.post(tap: .cghidEventTap)
            }

            Thread.sleep(forTimeInterval: 0.02)

            if let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) {
                keyUp.post(tap: .cghidEventTap)
            }

            Thread.sleep(forTimeInterval: 0.05)
        }
    }

    private func pressKey(_ key: String) throws {
        let keyCode = keyCodeForChar(key)

        if let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true) {
            keyDown.post(tap: .cghidEventTap)
        }

        Thread.sleep(forTimeInterval: 0.05)

        if let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) {
            keyUp.post(tap: .cghidEventTap)
        }

        Thread.sleep(forTimeInterval: 0.1)
    }

    private func clickMouse(x: Int, y: Int) throws {
        let point = CGPoint(x: x, y: y)

        if let mouseDown = CGEvent(mouseEventSource: nil, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left) {
            mouseDown.post(tap: .cghidEventTap)
        }

        Thread.sleep(forTimeInterval: 0.05)

        if let mouseUp = CGEvent(mouseEventSource: nil, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left) {
            mouseUp.post(tap: .cghidEventTap)
        }
    }

    private func keyCodeForChar(_ char: String) -> CGKeyCode {
        // Map common characters/keys to key codes
        let keyMap: [String: CGKeyCode] = [
            "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8,
            "v": 9, "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
            "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25,
            "7": 26, "-": 27, "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33,
            "i": 34, "p": 35, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42,
            ",": 43, "/": 44, "n": 45, "m": 46, ".": 47, " ": 49,
            "return": 36, "escape": 53, "delete": 51,
            "up": 126, "down": 125, "left": 123, "right": 124
        ]

        return keyMap[char.lowercased()] ?? 0
    }
}
```

### Step 2: Test action executor

Modify `Tests/test_parser.swift`:

```swift
import Foundation

let scenarioPath = "Tests/Scenarios/test_basic.scenario"

do {
    let scenario = try ScenarioParser.parse(file: scenarioPath)
    print("✅ Parsed scenario: \(scenario.name)")
    print("   Executing \(scenario.steps.count) steps...")

    let executor = ActionExecutor()
    for (i, step) in scenario.steps.enumerated() {
        print("\n   Step \(i + 1)/\(scenario.steps.count):")
        try executor.execute(step)
    }

    print("\n✅ All steps executed successfully")
} catch {
    print("❌ Execution failed: \(error)")
}
```

### Step 3: Run test

```bash
swift Tests/test_parser.swift
```

Expected: App launches, hotkey simulated, text typed (check `/tmp/zaplr-events.jsonl` for events)

### Step 4: Commit

```bash
git add Tests/ActionExecutor.swift Tests/test_parser.swift
git commit -m "feat(testing): add action executor for scenario steps"
```

---

## Task 5: WAL Comparator

**Files:**
- Create: `Tests/WALComparator.swift`
- Create: `Tests/test_comparator.swift` (for testing)

### Step 1: Create WALComparator

Create `Tests/WALComparator.swift`:

```swift
import Foundation
import CoreGraphics

struct WALComparator {
    enum ComparisonError: Error {
        case fileNotFound(String)
        case invalidJSON(line: Int, error: String)
        case eventMismatch(line: Int, expected: String, actual: String)
    }

    struct ComparisonResult {
        let passed: Bool
        let differences: [String]
    }

    /// Compare two WAL files
    static func compare(actual: String, golden: String) throws -> ComparisonResult {
        guard FileManager.default.fileExists(atPath: actual) else {
            throw ComparisonError.fileNotFound(actual)
        }

        guard FileManager.default.fileExists(atPath: golden) else {
            throw ComparisonError.fileNotFound(golden)
        }

        let actualContent = try String(contentsOfFile: actual)
        let goldenContent = try String(contentsOfFile: golden)

        let actualLines = actualContent.components(separatedBy: "\n").filter { !$0.isEmpty }
        let goldenLines = goldenContent.components(separatedBy: "\n").filter { !$0.isEmpty }

        var differences: [String] = []

        // Check line count
        if actualLines.count != goldenLines.count {
            differences.append("Line count mismatch: expected \(goldenLines.count), got \(actualLines.count)")
        }

        // Compare each line
        let minLines = min(actualLines.count, goldenLines.count)
        for i in 0..<minLines {
            do {
                try compareLine(
                    actual: actualLines[i],
                    golden: goldenLines[i],
                    lineNumber: i + 1,
                    differences: &differences
                )
            } catch {
                differences.append("Line \(i + 1): \(error)")
            }
        }

        return ComparisonResult(
            passed: differences.isEmpty,
            differences: differences
        )
    }

    private static func compareLine(
        actual: String,
        golden: String,
        lineNumber: Int,
        differences: inout [String]
    ) throws {
        guard let actualData = actual.data(using: .utf8),
              let goldenData = golden.data(using: .utf8) else {
            throw ComparisonError.invalidJSON(line: lineNumber, error: "Failed to encode as UTF-8")
        }

        guard let actualJSON = try? JSONSerialization.jsonObject(with: actualData) as? [String: Any],
              let goldenJSON = try? JSONSerialization.jsonObject(with: goldenData) as? [String: Any] else {
            throw ComparisonError.invalidJSON(line: lineNumber, error: "Failed to parse JSON")
        }

        // Normalize: remove ignorable fields
        let ignoredFields = ["timestamp", "session_id"]
        var normalizedActual = actualJSON
        var normalizedGolden = goldenJSON

        for field in ignoredFields {
            normalizedActual.removeValue(forKey: field)
            normalizedGolden.removeValue(forKey: field)
        }

        // Compare event type first
        guard let actualEvent = normalizedActual["event"] as? String,
              let goldenEvent = normalizedGolden["event"] as? String else {
            differences.append("Line \(lineNumber): Missing 'event' field")
            return
        }

        if actualEvent != goldenEvent {
            differences.append("Line \(lineNumber): Event mismatch - expected '\(goldenEvent)', got '\(actualEvent)'")
            return
        }

        // Compare all other fields
        for (key, goldenValue) in normalizedGolden {
            guard let actualValue = normalizedActual[key] else {
                differences.append("Line \(lineNumber): Missing field '\(key)'")
                continue
            }

            // Special handling for frame (with tolerance)
            if key == "frame" {
                if !compareFrames(
                    actual: actualValue,
                    golden: goldenValue,
                    tolerance: 2.0,
                    lineNumber: lineNumber,
                    differences: &differences
                ) {
                    continue
                }
            } else {
                // Compare values as strings
                let actualStr = "\(actualValue)"
                let goldenStr = "\(goldenValue)"

                if actualStr != goldenStr {
                    differences.append("Line \(lineNumber): Field '\(key)' mismatch - expected '\(goldenStr)', got '\(actualStr)'")
                }
            }
        }

        // Check for extra fields in actual
        for key in normalizedActual.keys where !normalizedGolden.keys.contains(key) {
            differences.append("Line \(lineNumber): Unexpected field '\(key)'")
        }
    }

    private static func compareFrames(
        actual: Any,
        golden: Any,
        tolerance: Double,
        lineNumber: Int,
        differences: inout [String]
    ) -> Bool {
        guard let actualFrame = actual as? [String: Any],
              let goldenFrame = golden as? [String: Any] else {
            differences.append("Line \(lineNumber): Invalid frame format")
            return false
        }

        let keys = ["x", "y", "width", "height"]
        var hasDifference = false

        for key in keys {
            guard let actualVal = actualFrame[key] as? Int,
                  let goldenVal = goldenFrame[key] as? Int else {
                differences.append("Line \(lineNumber): Frame.\(key) missing or invalid")
                hasDifference = true
                continue
            }

            let diff = abs(Double(actualVal - goldenVal))
            if diff > tolerance {
                differences.append("Line \(lineNumber): Frame.\(key) out of tolerance - expected \(goldenVal), got \(actualVal) (diff: \(diff) > \(tolerance))")
                hasDifference = true
            }
        }

        return !hasDifference
    }
}
```

### Step 2: Create test comparator script

Create `Tests/test_comparator.swift`:

```swift
import Foundation

// Create test WAL files
let actualWAL = """
{"timestamp":"2025-10-20T10:00:00Z","session_id":"test1","event":"app_launched"}
{"timestamp":"2025-10-20T10:00:01Z","session_id":"test1","event":"hotkey_pressed"}
{"timestamp":"2025-10-20T10:00:02Z","session_id":"test1","event":"overlay_shown","target_app":"Helium","elements_count":72}
"""

let goldenWAL = """
{"timestamp":"2025-10-19T09:00:00Z","session_id":"test2","event":"app_launched"}
{"timestamp":"2025-10-19T09:00:01Z","session_id":"test2","event":"hotkey_pressed"}
{"timestamp":"2025-10-19T09:00:02Z","session_id":"test2","event":"overlay_shown","target_app":"Helium","elements_count":72}
"""

let tmpActual = "/tmp/test_actual.jsonl"
let tmpGolden = "/tmp/test_golden.jsonl"

try actualWAL.write(toFile: tmpActual, atomically: true, encoding: .utf8)
try goldenWAL.write(toFile: tmpGolden, atomically: true, encoding: .utf8)

// Test comparison
do {
    let result = try WALComparator.compare(actual: tmpActual, golden: tmpGolden)

    if result.passed {
        print("✅ Comparison PASSED")
    } else {
        print("❌ Comparison FAILED")
        print("   Differences:")
        for diff in result.differences {
            print("     - \(diff)")
        }
    }
} catch {
    print("❌ Comparison error: \(error)")
}

// Cleanup
try? FileManager.default.removeItem(atPath: tmpActual)
try? FileManager.default.removeItem(atPath: tmpGolden)
```

### Step 3: Test comparator

```bash
swift Tests/test_comparator.swift
```

Expected output: `✅ Comparison PASSED` (since only timestamps and session_id differ)

### Step 4: Test with actual difference

Modify the golden WAL to have different elements_count:

```swift
let goldenWAL = """
...
{"timestamp":"2025-10-19T09:00:02Z","session_id":"test2","event":"overlay_shown","target_app":"Helium","elements_count":68}
"""
```

Run again - expected: `❌ Comparison FAILED` with diff showing the mismatch

### Step 5: Commit

```bash
git add Tests/WALComparator.swift Tests/test_comparator.swift
git commit -m "feat(testing): add WAL comparator with tolerance support"
```

---

## Task 6: Main Test Runner

**Files:**
- Create: `Tests/TestRunner.swift` (consolidates everything)
- Create: `Tests/Scenarios/basic_flow.scenario` (first real scenario)
- Create: `Tests/Golden/.gitkeep` (for golden files directory)

### Step 1: Create comprehensive TestRunner

Create `Tests/TestRunner.swift`:

```swift
import Foundation

class TestRunner {
    enum RunMode {
        case run        // Execute and compare
        case record     // Execute and save as golden
    }

    private let executor = ActionExecutor()

    func run(scenarioPath: String, mode: RunMode) throws {
        print("🧪 Test Runner")
        print("   Scenario: \(scenarioPath)")
        print("   Mode: \(mode)")
        print()

        // Parse scenario
        print("📖 Parsing scenario...")
        let scenario = try ScenarioParser.parse(file: scenarioPath)
        print("   ✓ Loaded '\(scenario.name)'")
        print("   ✓ \(scenario.steps.count) steps")
        print()

        // Clear previous WAL
        let walPath = "/tmp/zaplr-events.jsonl"
        try? FileManager.default.removeItem(atPath: walPath)

        // Execute scenario
        print("▶️  Executing scenario...")
        for (i, step) in scenario.steps.enumerated() {
            print("   Step \(i + 1)/\(scenario.steps.count): \(step.action)")
            try executor.execute(step)
        }
        print("   ✓ All steps completed")
        print()

        // Wait a moment for final events to be written
        Thread.sleep(forTimeInterval: 0.5)

        // Get scenario name for golden file
        let scenarioFileName = URL(fileURLWithPath: scenarioPath).deletingPathExtension().lastPathComponent
        let goldenPath = "Tests/Golden/\(scenarioFileName).golden.jsonl"

        switch mode {
        case .record:
            // Save WAL as golden file
            print("💾 Recording golden file...")
            try FileManager.default.copyItem(atPath: walPath, toPath: goldenPath)
            print("   ✓ Saved to \(goldenPath)")
            print()
            print("✅ Golden file recorded successfully")

        case .run:
            // Compare with golden file
            print("🔍 Comparing with golden file...")
            let result = try WALComparator.compare(actual: walPath, golden: goldenPath)

            if result.passed {
                print("   ✓ All events match")
                print()
                print("✅ TEST PASSED")
            } else {
                print("   ✗ Found differences:")
                for diff in result.differences {
                    print("     • \(diff)")
                }
                print()
                print("❌ TEST FAILED")
                throw TestError.comparisonFailed(differences: result.differences)
            }
        }
    }

    enum TestError: Error {
        case comparisonFailed(differences: [String])
    }
}

// Main entry point
if CommandLine.arguments.count < 2 {
    print("Usage: swift TestRunner.swift <scenario-file> [--record]")
    exit(1)
}

let scenarioPath = CommandLine.arguments[1]
let isRecording = CommandLine.arguments.contains("--record")
let mode: TestRunner.RunMode = isRecording ? .record : .run

do {
    let runner = TestRunner()
    try runner.run(scenarioPath: scenarioPath, mode: mode)
} catch {
    print("\n💥 Error: \(error)")
    exit(1)
}
```

### Step 2: Create first real scenario

Create `Tests/Scenarios/basic_flow.scenario`:

```yaml
name: "Basic flow - hotkey to selection"
target_app: "Helium"
timeout: 15

steps:
  - action: launch_app

  - action: wait
    duration: 2

  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"

  - action: wait_for_event
    event: "overlay_shown"
    timeout: 5

  - action: type
    text: "github"

  - action: wait
    duration: 0.5

  - action: key
    key: "return"

  - action: wait_for_event
    event: "element_selected"
    timeout: 3

  - action: quit_app
```

### Step 3: Create golden directory

```bash
mkdir -p Tests/Golden
touch Tests/Golden/.gitkeep
```

### Step 4: Record golden file

```bash
swift Tests/TestRunner.swift Tests/Scenarios/basic_flow.scenario --record
```

Expected: Golden file created at `Tests/Golden/basic_flow.golden.jsonl`

Verify:
```bash
cat Tests/Golden/basic_flow.golden.jsonl | jq .
```

### Step 5: Run test against golden

```bash
swift Tests/TestRunner.swift Tests/Scenarios/basic_flow.scenario
```

Expected: `✅ TEST PASSED`

### Step 6: Commit

```bash
git add Tests/TestRunner.swift Tests/Scenarios/basic_flow.scenario Tests/Golden/
git commit -m "feat(testing): add main test runner with record/run modes"
```

---

## Task 7: Shell Script Interface

**Files:**
- Create: `test.sh` (shell script wrapper)
- Modify: `test.sh` (make executable)

### Step 1: Create test.sh script

Create `test.sh`:

```bash
#!/bin/bash

set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
TESTS_DIR="$SCRIPT_DIR/Tests"
SCENARIOS_DIR="$TESTS_DIR/Scenarios"
GOLDEN_DIR="$TESTS_DIR/Golden"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

usage() {
    echo "Usage: $0 <command> [args]"
    echo ""
    echo "Commands:"
    echo "  run <scenario>      Run a test scenario and compare with golden"
    echo "  record <scenario>   Record a new golden file for a scenario"
    echo "  list                List all available test scenarios"
    echo "  all                 Run all test scenarios"
    echo ""
    echo "Examples:"
    echo "  $0 run basic_flow"
    echo "  $0 record basic_flow"
    echo "  $0 all"
    exit 1
}

list_scenarios() {
    echo "Available test scenarios:"
    echo ""
    for scenario in "$SCENARIOS_DIR"/*.scenario; do
        if [ -f "$scenario" ]; then
            basename=$(basename "$scenario" .scenario)
            has_golden=""
            if [ -f "$GOLDEN_DIR/$basename.golden.jsonl" ]; then
                has_golden=" ${GREEN}[has golden]${NC}"
            else
                has_golden=" ${YELLOW}[no golden]${NC}"
            fi
            echo -e "  - $basename$has_golden"
        fi
    done
}

run_scenario() {
    scenario_name=$1
    scenario_file="$SCENARIOS_DIR/${scenario_name}.scenario"

    if [ ! -f "$scenario_file" ]; then
        echo -e "${RED}Error: Scenario '$scenario_name' not found${NC}"
        echo "Run '$0 list' to see available scenarios"
        exit 1
    fi

    echo -e "${YELLOW}Running scenario: $scenario_name${NC}"
    echo ""

    if swift "$TESTS_DIR/TestRunner.swift" "$scenario_file"; then
        echo ""
        echo -e "${GREEN}✅ Test PASSED: $scenario_name${NC}"
        return 0
    else
        echo ""
        echo -e "${RED}❌ Test FAILED: $scenario_name${NC}"
        return 1
    fi
}

record_scenario() {
    scenario_name=$1
    scenario_file="$SCENARIOS_DIR/${scenario_name}.scenario"

    if [ ! -f "$scenario_file" ]; then
        echo -e "${RED}Error: Scenario '$scenario_name' not found${NC}"
        echo "Run '$0 list' to see available scenarios"
        exit 1
    fi

    echo -e "${YELLOW}Recording golden for: $scenario_name${NC}"
    echo ""

    swift "$TESTS_DIR/TestRunner.swift" "$scenario_file" --record

    echo ""
    echo -e "${GREEN}✅ Golden file recorded: $scenario_name${NC}"
}

run_all() {
    echo -e "${YELLOW}Running all test scenarios...${NC}"
    echo ""

    passed=0
    failed=0
    failed_tests=()

    for scenario in "$SCENARIOS_DIR"/*.scenario; do
        if [ -f "$scenario" ]; then
            scenario_name=$(basename "$scenario" .scenario)

            # Check if golden exists
            if [ ! -f "$GOLDEN_DIR/${scenario_name}.golden.jsonl" ]; then
                echo -e "${YELLOW}⚠️  Skipping $scenario_name (no golden file)${NC}"
                echo ""
                continue
            fi

            if run_scenario "$scenario_name"; then
                ((passed++))
            else
                ((failed++))
                failed_tests+=("$scenario_name")
            fi
            echo ""
        fi
    done

    echo "======================================"
    echo "Test Summary"
    echo "======================================"
    echo -e "${GREEN}Passed: $passed${NC}"
    echo -e "${RED}Failed: $failed${NC}"

    if [ $failed -gt 0 ]; then
        echo ""
        echo "Failed tests:"
        for test in "${failed_tests[@]}"; do
            echo -e "  ${RED}✗${NC} $test"
        done
        exit 1
    fi

    echo ""
    echo -e "${GREEN}✅ All tests passed!${NC}"
}

# Main command dispatcher
case "${1:-}" in
    run)
        if [ -z "${2:-}" ]; then
            echo "Error: scenario name required"
            usage
        fi
        run_scenario "$2"
        ;;
    record)
        if [ -z "${2:-}" ]; then
            echo "Error: scenario name required"
            usage
        fi
        record_scenario "$2"
        ;;
    list)
        list_scenarios
        ;;
    all)
        run_all
        ;;
    *)
        usage
        ;;
esac
```

### Step 2: Make executable

```bash
chmod +x test.sh
```

### Step 3: Test the script

List scenarios:
```bash
./test.sh list
```

Expected output:
```
Available test scenarios:

  - basic_flow [has golden]
```

Run a test:
```bash
./test.sh run basic_flow
```

Expected: Test runs and shows result

### Step 4: Commit

```bash
git add test.sh
git commit -m "feat(testing): add shell script interface for running tests"
```

---

## Task 8: Documentation and Final Touches

**Files:**
- Create: `Tests/README.md`
- Modify: `README.md` (add testing section)

### Step 1: Create Tests README

Create `Tests/README.md`:

```markdown
# Zaplr Test Suite

## Overview

End-to-end test suite for Zaplr using behavioral snapshots and WAL (Write-Ahead Log) comparison.

## Running Tests

### Run all tests
```bash
./test.sh all
```

### Run a specific test
```bash
./test.sh run basic_flow
```

### List available tests
```bash
./test.sh list
```

## Creating New Tests

### 1. Create scenario file

Create `Tests/Scenarios/my_test.scenario`:

```yaml
name: "Description of test"
target_app: "AppName"
timeout: 10

steps:
  - action: launch_app
  - action: wait
    duration: 2
  - action: hotkey
    keys: "cmd+alt+ctrl+shift+f"
  # ... more steps
  - action: quit_app
```

### 2. Record golden file

```bash
./test.sh record my_test
```

This will:
1. Execute the scenario
2. Capture the WAL
3. Save it as `Tests/Golden/my_test.golden.jsonl`

### 3. Run the test

```bash
./test.sh run my_test
```

## Available Actions

- `launch_app` - Launch Zaplr
- `quit_app` - Quit Zaplr
- `wait` - Wait for duration (seconds)
  - `duration: 2.0`
- `wait_for_event` - Wait for specific event in WAL
  - `event: "overlay_shown"`
  - `timeout: 5.0`
- `hotkey` - Press hotkey combination
  - `keys: "cmd+alt+f"`
- `type` - Type text
  - `text: "hello"`
- `key` - Press single key
  - `key: "return"` or `key: "escape"` or `key: "up"`
- `mouse_click` - Click at coordinates
  - `x: 100`, `y: 200`

## Updating Golden Files

When you intentionally change behavior:

1. Verify the change is correct by running the test and reviewing the diff
2. Update the golden file:
   ```bash
   ./test.sh record <scenario_name>
   ```
3. Commit the updated golden file with your code changes

## Debugging Failed Tests

When a test fails:

1. Check the diff output to see what changed
2. Review the actual WAL:
   ```bash
   cat /tmp/zaplr-events.jsonl | jq .
   ```
3. Review the golden WAL:
   ```bash
   cat Tests/Golden/<scenario>.golden.jsonl | jq .
   ```
4. Determine if the change is:
   - **Bug**: Fix the code
   - **Intentional**: Update the golden file

## Test Events

Events logged to WAL:

- `app_launched` - App started
- `app_terminated` - App exited
- `hotkey_pressed` - Global hotkey triggered
- `overlay_shown` - Overlay appeared (with target_app, elements_count)
- `overlay_hidden` - Overlay closed
- `search_query_changed` - Search query updated (with query, results_count)
- `selection_changed` - Different element selected (with index, title, method)
- `spatial_navigation` - Arrow key navigation (with direction, from_index, to_index)
- `element_selected` - Element chosen (with title, click_type, frame)
- `click_simulated` - Mouse click executed (with x, y, type)
- `accessibility_error` - Accessibility permission issue (with error)
- `extraction_failed` - Element extraction failed (with target_app, reason)

## CI/CD Integration

Tests run automatically on:
- Every commit (via pre-commit hook)
- Every push to main/feature branches (via GitHub Actions)

To skip pre-commit hook (not recommended):
```bash
git commit --no-verify
```
```

### Step 2: Add testing section to main README

Add to main `README.md`:

```markdown
## Testing

Zaplr includes an end-to-end test suite to prevent regressions.

### Running Tests

```bash
# Run all tests
./test.sh all

# Run specific test
./test.sh run basic_flow

# List available tests
./test.sh list
```

See [Tests/README.md](Tests/README.md) for detailed testing documentation.
```

### Step 3: Create .gitignore entries

Add to `.gitignore`:

```
# Test artifacts
/tmp/zaplr-events.jsonl
Tests/.build/
```

### Step 4: Commit

```bash
git add Tests/README.md README.md .gitignore
git commit -m "docs(testing): add comprehensive testing documentation"
```

---

## Summary

Phase 1 implementation complete! You now have:

✅ WAL event logger with JSON Lines format
✅ Event logging integrated throughout the app
✅ Scenario parser (YAML)
✅ Action executor (keyboard, mouse simulation)
✅ WAL comparator with tolerance
✅ Main test runner (run/record modes)
✅ Shell script interface (`test.sh`)
✅ First working test (`basic_flow`)
✅ Complete documentation

**Next steps:** Move to Phase 2 to create the remaining 7 test scenarios.

**Estimated time for Phase 1:** 10-14 hours ✅
