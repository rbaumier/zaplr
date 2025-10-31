import Foundation

/// Thread-safe event logger for test mode
/// Writes events to /tmp/zaplr-events.jsonl in JSON Lines format
class EventLogger {
    static let shared = EventLogger()

    private let isEnabled: Bool
    private let sessionId: String
    private let logFilePath = "/tmp/zaplr-events.jsonl"
    private let logQueue = DispatchQueue(label: "com.zaplr.eventlogger", qos: .utility)
    private var fileHandle: FileHandle?

    private init() {
        // Enable logging when Zaplr_TEST_MODE=1 environment variable is set
        // TEMPORARY: Always enabled for testing - remove this line for production
        self.isEnabled = true  // ProcessInfo.processInfo.environment["Zaplr_TEST_MODE"] == "1"
        self.sessionId = UUID().uuidString

        if isEnabled {
            setupLogFile()
        }
    }

    deinit {
        if let handle = fileHandle {
            try? handle.close()
        }
    }

    private func setupLogFile() {
        let fileManager = FileManager.default
        let logFileURL = URL(fileURLWithPath: logFilePath)

        // Create file if it doesn't exist
        if !fileManager.fileExists(atPath: logFilePath) {
            fileManager.createFile(atPath: logFilePath, contents: nil)
        }

        // Open file for appending
        do {
            fileHandle = try FileHandle(forWritingTo: logFileURL)
            fileHandle?.seekToEndOfFile()
        } catch {
            print("⚠️ Failed to open log file for writing: \(error)")
        }
    }

    /// Log an event (thread-safe)
    func log(_ event: TestEvent) {
        guard isEnabled, let handle = fileHandle else { return }

        logQueue.async { [weak self] in
            guard let self = self else { return }

            let json = event.toJSON(sessionId: self.sessionId)

            do {
                let jsonData = try JSONSerialization.data(withJSONObject: json, options: [])

                // Write JSON line
                handle.write(jsonData)

                // Write newline
                if let newline = "\n".data(using: .utf8) {
                    handle.write(newline)
                }

                // Flush to ensure immediate write
                if #available(macOS 10.15, *) {
                    try handle.synchronize()
                }

            } catch {
                print("⚠️ Failed to write event to log: \(error)")
            }
        }
    }

    /// Clear the log file (useful for test isolation)
    func clearLog() {
        guard isEnabled else { return }

        logQueue.sync {
            do {
                // Close existing handle
                if let handle = fileHandle {
                    try handle.close()
                    fileHandle = nil
                }

                // Truncate file
                try "".write(toFile: logFilePath, atomically: true, encoding: .utf8)

                // Reopen file
                setupLogFile()

            } catch {
                print("⚠️ Failed to clear log file: \(error)")
            }
        }
    }

    /// Get current session ID
    func getSessionId() -> String {
        return sessionId
    }
}
