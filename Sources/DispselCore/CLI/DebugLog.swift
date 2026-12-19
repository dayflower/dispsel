import Foundation

/// Diagnostic output for troubleshooting display enumeration
///
/// Enabled by setting the `DISPSEL_DEBUG` environment variable (to any value).
/// Messages go to stderr, prefixed with `[debug]`, so normal output is unaffected.
enum DebugLog {
    /// Whether debug output is enabled
    static let isEnabled = ProcessInfo.processInfo.environment["DISPSEL_DEBUG"] != nil

    /// Print a debug message to stderr if debug output is enabled
    /// - Parameter message: Message, evaluated only when enabled
    static func log(_ message: @autoclosure () -> String) {
        guard isEnabled else { return }
        fputs("[debug] \(message())\n", stderr)
    }
}
