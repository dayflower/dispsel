#if os(Windows)
import CWinDisplay
import WinSDK

/// Owns a physical monitor handle from the Monitor Configuration API
///
/// The handle is released with `DestroyPhysicalMonitor` when the last
/// reference goes away, so copies of a `Display` share one handle safely.
final class PhysicalMonitorHandle {
    /// Physical monitor handle for VCP read/write
    let handle: HANDLE

    /// Description reported by the Monitor Configuration API
    /// (often a generic name such as "Generic PnP Monitor")
    let description: String

    init(handle: HANDLE, description: String) {
        self.handle = handle
        self.description = description
    }

    deinit {
        DestroyPhysicalMonitor(handle)
    }
}
#endif
