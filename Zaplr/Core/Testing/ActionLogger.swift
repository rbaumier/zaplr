import Foundation

/// Thread-safe logger for recording test actions to a file
/// Used in testing mode to verify application behavior without executing actual UI operations
class ActionLogger {
    static let shared = ActionLogger()

    private var logFilePath: String?
    private let queue = DispatchQueue(label: "com.zaplr.actionlogger", qos: .utility)
    private var fileHandle: FileHandle?

    private init() {}

    /// Configure the logger with a log file path
    /// - Parameter path: Path to the log file where actions will be written
    func configure(logPath: String) {
        queue.sync {
            self.logFilePath = logPath

            // Create file if it doesn't exist
            let fileURL = URL(fileURLWithPath: logPath)
            if !FileManager.default.fileExists(atPath: logPath) {
                // Create parent directory if needed
                let parentDir = fileURL.deletingLastPathComponent()
                try? FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

                // Create empty file
                FileManager.default.createFile(atPath: logPath, contents: nil)
            }

            // Open file handle for writing
            if let handle = FileHandle(forWritingAtPath: logPath) {
                self.fileHandle = handle
                handle.seekToEndOfFile()
            }
        }
    }

    /// Log an action to the test file
    /// - Parameter action: The action description to log
    /// Format: [ISO8601 timestamp] ACTION: action_description
    func log(_ action: String) {
        queue.sync {
            guard let fileHandle = self.fileHandle else {
                // Fallback to stderr if not configured
                fputs("⚠️ ActionLogger not configured, action: \(action)\n", stderr)
                return
            }

            let timestamp = ISO8601DateFormatter().string(from: Date())
            let logLine = "[\(timestamp)] ACTION: \(action)\n"

            if let data = logLine.data(using: .utf8) {
                fileHandle.write(data)
                // Force flush to ensure immediate write (no buffering)
                if #available(macOS 10.15, *) {
                    try? fileHandle.synchronize()
                }
            }
        }
    }

    /// Log an action with additional context
    /// - Parameters:
    ///   - action: The action description
    ///   - context: Additional context information (e.g., keyboard shortcuts, element IDs)
    func log(_ action: String, context: [String: String]) {
        let contextStr = context.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
        log("\(action) (\(contextStr))")
    }

    /// Close the log file and cleanup
    func close() {
        queue.sync {
            try? fileHandle?.close()
            fileHandle = nil
            logFilePath = nil
        }
    }

    /// Read all logged actions from the file
    /// Useful for test validation
    /// - Returns: Array of action strings, or empty array if file doesn't exist
    func readActions() -> [String] {
        guard let path = logFilePath else { return [] }
        guard let content = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }

        return content
            .split(separator: "\n")
            .compactMap { line in
                // Extract just the action part after "ACTION: "
                if let range = line.range(of: "ACTION: ") {
                    return String(line[range.upperBound...])
                }
                return nil
            }
    }

    deinit {
        try? fileHandle?.close()
    }
}
