import Foundation

class PerformanceProfiler {
    private var timings: [String: TimeInterval] = [:]
    private var startTimes: [String: CFAbsoluteTime] = [:]
    private let lock = NSLock()  // Thread-safety lock

    static let shared = PerformanceProfiler()

    func start(_ key: String) {
        lock.lock()
        defer { lock.unlock() }
        startTimes[key] = CFAbsoluteTimeGetCurrent()
    }

    func end(_ key: String) {
        lock.lock()
        defer { lock.unlock() }
        guard let startTime = startTimes[key] else { return }
        let elapsed = (CFAbsoluteTimeGetCurrent() - startTime) * 1000
        timings[key] = elapsed
        debugLog("⏱️ \(key): \(String(format: "%.2f", elapsed))ms")
        startTimes.removeValue(forKey: key)
    }

    func report() -> String {
        lock.lock()
        defer { lock.unlock() }
        var report = "\n┌────── PERFORMANCE REPORT ──────┐\n"
        let sortedTimings = timings.sorted { $0.value > $1.value }
        for (key, ms) in sortedTimings {
            report += "│ \(key.padding(toLength: 30, withPad: " ", startingAt: 0)): \(String(format: "%6.2f", ms))ms │\n"
        }
        let total = timings.values.reduce(0, +)
        report += "├────────────────────────────────┤\n"
        report += "│ TOTAL: \(String(format: "%6.2f", total))ms                  │\n"
        report += "└────────────────────────────────┘"
        return report
    }

    func reset() {
        lock.lock()
        defer { lock.unlock() }
        timings.removeAll()
        startTimes.removeAll()
    }
}
