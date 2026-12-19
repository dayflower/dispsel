#if os(Windows)
import CWinDisplay
import WinSDK

/// Owns a physical monitor handle from the Monitor Configuration API
///
/// The handle is released with `DestroyPhysicalMonitor` when the last
/// reference goes away, so copies of a `Display` share one handle safely.
final class PhysicalMonitorHandle {
    /// Physical monitor handle for VCP read/write
    ///
    /// The value is an identifier issued by the Monitor Configuration API, not a
    /// pointer, and 0 (NULL) is a valid handle (often the first monitor).
    /// Swift imports NULL as nil, so the handle is optional and nil is used as is.
    let handle: HANDLE?

    /// Description reported by the Monitor Configuration API
    /// (often a generic name such as "Generic PnP Monitor")
    let description: String

    init(handle: HANDLE?, description: String) {
        self.handle = handle
        self.description = description
    }

    deinit {
        DestroyPhysicalMonitor(handle)
    }
}
#endif
