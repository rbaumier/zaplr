import Foundation

private let logQueue = DispatchQueue(label: "com.zaplr.logger", qos: .utility)
private let logURL = URL(fileURLWithPath: "/tmp/zaplr-debug.log")

/// Appends a timestamped line to /tmp/zaplr-debug.log, off the calling thread.
func debugLog(_ message: String) {
    let line = "[\(Date().formatted(date: .omitted, time: .standard))] \(message)\n"
    logQueue.async {
        guard let handle = try? FileHandle(forWritingTo: logURL) else {
            try? Data(line.utf8).write(to: logURL)
            return
        }
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: Data(line.utf8))
    }
}
