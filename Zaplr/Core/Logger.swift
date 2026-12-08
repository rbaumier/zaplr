import Foundation
import os

private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.rbaumier.Zaplr", category: "app")

/// Logs at debug level to the unified log, which keeps it in memory only:
/// `log stream --level debug --predicate 'subsystem == "com.rbaumier.Zaplr"'`.
/// Messages carry diagnostics only (statuses, counts, bundle ids), never user content, so they are public.
func debugLog(_ message: String) {
    logger.debug("\(message, privacy: .public)")
}
