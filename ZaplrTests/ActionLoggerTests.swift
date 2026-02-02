import XCTest
@testable import Zaplr

final class ActionLoggerTests: XCTestCase {

    private var tempDir: URL!
    private var logPath: String!
    private let logger = ActionLogger.shared

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ActionLoggerTests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        logPath = tempDir.appendingPathComponent("test.log").path
    }

    override func tearDown() {
        logger.close()
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    // MARK: - Round-trip: configure + log + readActions

    func testLogAndReadRoundTrip() {
        logger.configure(logPath: logPath)
        logger.log("click_button")
        logger.log("type_text")

        let actions = logger.readActions()
        XCTAssertEqual(actions.count, 2)
        XCTAssertEqual(actions[0], "click_button")
        XCTAssertEqual(actions[1], "type_text")
    }

    // MARK: - Log with context

    func testLogWithContext() {
        logger.configure(logPath: logPath)
        logger.log("press_key", context: ["key": "Enter", "modifier": "Cmd"])

        let actions = logger.readActions()
        XCTAssertEqual(actions.count, 1)
        // Context is formatted as key=value pairs inside parentheses
        let action = actions[0]
        XCTAssertTrue(action.hasPrefix("press_key ("))
        XCTAssertTrue(action.contains("key=Enter"))
        XCTAssertTrue(action.contains("modifier=Cmd"))
    }

    // MARK: - Close

    func testCloseNilsFileHandle() {
        logger.configure(logPath: logPath)
        logger.log("before_close")
        logger.close()

        // After close, readActions returns [] because logFilePath is nil
        let actions = logger.readActions()
        XCTAssertTrue(actions.isEmpty)
    }

    // MARK: - Empty file

    func testEmptyLogReturnsEmpty() {
        logger.configure(logPath: logPath)
        let actions = logger.readActions()
        XCTAssertTrue(actions.isEmpty)
    }

    // MARK: - File creation

    func testConfigureCreatesFileIfMissing() {
        let newPath = tempDir.appendingPathComponent("subdir/nested.log").path
        logger.configure(logPath: newPath)
        XCTAssertTrue(FileManager.default.fileExists(atPath: newPath))
    }

    // MARK: - Multiple logs

    func testMultipleLogs() {
        logger.configure(logPath: logPath)
        for i in 0..<10 {
            logger.log("action_\(i)")
        }
        let actions = logger.readActions()
        XCTAssertEqual(actions.count, 10)
        XCTAssertEqual(actions.first, "action_0")
        XCTAssertEqual(actions.last, "action_9")
    }

    // MARK: - Timestamp format

    func testLogContainsISO8601Timestamp() {
        logger.configure(logPath: logPath)
        logger.log("test_action")

        let content = try? String(contentsOfFile: logPath, encoding: .utf8)
        XCTAssertNotNil(content)
        // ISO8601 format: [2024-01-01T00:00:00Z]
        XCTAssertTrue(content?.contains("ACTION: test_action") ?? false)
        // Check timestamp bracket format
        XCTAssertTrue(content?.hasPrefix("[") ?? false)
    }
}

// MARK: - TestingEnvironment

final class TestingEnvironmentTests: XCTestCase {

    func testExecuteCallsNormalActionInNonTestMode() {
        let env = TestingEnvironment.shared
        // In xcodebuild test, isTestMode is false (no -isTesting arg)
        var called = false
        env.execute(actionName: "test_action") {
            called = true
        }
        XCTAssertTrue(called, "normalAction should be called when not in test mode")
    }

    func testExecuteWithReturnValueInNonTestMode() {
        let env = TestingEnvironment.shared
        let result: Int? = env.execute(actionName: "compute") {
            return 42
        }
        XCTAssertEqual(result, 42)
    }

    func testExecuteWithContextCallsNormalAction() {
        let env = TestingEnvironment.shared
        var called = false
        env.execute(actionName: "ctx_action", context: ["key": "val"]) {
            called = true
        }
        XCTAssertTrue(called)
    }
}
