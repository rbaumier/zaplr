import Foundation

/// Centralized logging utility for Zaplr
/// Provides thread-safe file-based logging with timestamps
///
/// Thread-safety: All file operations are serialized via a DispatchQueue.
/// The serial queue ensures that seekToEndOfFile() + write() operations
/// are atomic within this process, preventing interleaved output.
/// DateFormatter access is also serialized by the same queue.
class Logger {
    // Singleton instance
    static let shared = Logger()

    // Log file path (from Constants)
    private let logPath = Constants.debugLogPath

    // Queue for thread-safe file operations
    private let queue = DispatchQueue(label: "com.zaplr.logger", qos: .utility)

    // Date formatter (NOT thread-safe — accessed only within serial queue)
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter
    }()

    private init() {}

    /// Log a message to the debug log file
    /// - Parameter message: The message to log
    func log(_ message: String) {
        // Capture time at call site; format inside queue (DateFormatter is not thread-safe)
        let now = Date()
        queue.async { [self] in
            let timestamp = dateFormatter.string(from: now)
            let logMessage = "[\(timestamp)] \(message)\n"

            guard let data = logMessage.data(using: .utf8) else { return }

            if FileManager.default.fileExists(atPath: Constants.debugLogPath) {
                // Append to existing file
                if let fileHandle = FileHandle(forWritingAtPath: Constants.debugLogPath) {
                    fileHandle.seekToEndOfFile()
                    fileHandle.write(data)
                    fileHandle.closeFile()
                }
            } else {
                // Create new file
                try? data.write(to: URL(fileURLWithPath: Constants.debugLogPath))
            }
        }
    }
}

/// Global convenience function for logging
/// Maintains backward compatibility with existing code
func debugLog(_ message: String) {
    Logger.shared.log(message)
}
