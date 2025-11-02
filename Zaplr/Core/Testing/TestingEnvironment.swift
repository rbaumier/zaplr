import Foundation

/// Singleton that manages the testing environment and configuration
/// Detects test mode, configures ActionLogger, and provides testing state
class TestingEnvironment {
    static let shared = TestingEnvironment()

    /// Whether the application is running in test mode
    private(set) var isTestMode: Bool = false

    /// Path to the test log file (set via TEST_LOG_PATH environment variable)
    private(set) var testLogPath: String?

    private init() {
        detectTestMode()
    }

    /// Detect if the application is running in test mode
    /// Checks for -isTesting launch argument and TEST_LOG_PATH environment variable
    private func detectTestMode() {
        let arguments = ProcessInfo.processInfo.arguments
        let hasTestingArgument = arguments.contains("-isTesting")

        if hasTestingArgument {
            isTestMode = true

            // Get log path from environment variable
            if let logPath = ProcessInfo.processInfo.environment["TEST_LOG_PATH"] {
                testLogPath = logPath
                ActionLogger.shared.configure(logPath: logPath)
                debugLog("🧪 Test mode ENABLED - logging to: \(logPath)")
            } else {
                debugLog("⚠️ Test mode enabled but TEST_LOG_PATH not set")
            }
        } else {
            debugLog("🎬 Running in normal mode (not testing)")
        }
    }

    /// Execute action in appropriate mode:
    /// - Test mode: Log the action via ActionLogger
    /// - Normal mode: Execute the provided closure
    /// - Parameters:
    ///   - actionName: Name of the action for logging
    ///   - normalAction: Closure to execute in normal mode
    func execute(actionName: String, normalAction: () -> Void) {
        if isTestMode {
            ActionLogger.shared.log(actionName)
        } else {
            normalAction()
        }
    }

    /// Execute action with context in appropriate mode
    /// - Parameters:
    ///   - actionName: Name of the action for logging
    ///   - context: Additional context information
    ///   - normalAction: Closure to execute in normal mode
    func execute(actionName: String, context: [String: String], normalAction: () -> Void) {
        if isTestMode {
            ActionLogger.shared.log(actionName, context: context)
        } else {
            normalAction()
        }
    }

    /// Execute action with return value
    /// - Parameters:
    ///   - actionName: Name of the action for logging
    ///   - normalAction: Closure to execute in normal mode
    /// - Returns: Result from normalAction, or nil in test mode
    func execute<T>(actionName: String, normalAction: () -> T) -> T? {
        if isTestMode {
            ActionLogger.shared.log(actionName)
            return nil
        } else {
            return normalAction()
        }
    }

    /// Cleanup test environment (close log files, etc.)
    func cleanup() {
        if isTestMode {
            ActionLogger.shared.close()
            debugLog("🧪 Test environment cleaned up")
        }
    }
}
