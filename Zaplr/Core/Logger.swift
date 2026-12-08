import Foundation
import os

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.rbaumier.Zaplr", category: "app")

/// Logs to the unified log (Console.app, `log stream --predicate 'subsystem == "com.rbaumier.Zaplr"'`).
/// Messages carry diagnostics only (statuses, counts, bundle ids), never user content, so they are public.
func debugLog(_ message: String) {
    logger.notice("\(message, privacy: .public)")
}
