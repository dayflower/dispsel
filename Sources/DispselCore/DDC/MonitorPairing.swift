import Foundation

/// Pairs physical monitors with DisplayConfig targets on Windows
///
/// Physical monitors come per `HMONITOR` (identified by its GDI device name,
/// e.g. `\\.\DISPLAY1`), and DisplayConfig targets per path (with the GDI
/// device name of the path's source). When one `HMONITOR` has several physical
/// monitors (mirroring), they are paired with the targets of the same source
/// in order. This is a best-effort mapping.
enum MonitorPairing {
    /// Pair physical monitors with targets
    ///
    /// - Parameters:
    ///   - monitors: Physical monitors grouped by GDI device name, in enumeration order
    ///   - targets: DisplayConfig targets with the GDI device name of their source, in path order
    /// - Returns: Every physical monitor in order, with its target or nil if none is left
    static func pair<Monitor, Target>(
        monitors: [(gdiDeviceName: String, physicalMonitors: [Monitor])],
        targets: [(gdiDeviceName: String, target: Target)],
    ) -> [(monitor: Monitor, target: Target?)] {
        var remainingTargets: [String: [Target]] = [:]
        for (gdiDeviceName, target) in targets {
            remainingTargets[gdiDeviceName, default: []].append(target)
        }

        var result: [(monitor: Monitor, target: Target?)] = []
        for (gdiDeviceName, physicalMonitors) in monitors {
            for monitor in physicalMonitors {
                var candidates = remainingTargets[gdiDeviceName] ?? []
                let target = candidates.isEmpty ? nil : candidates.removeFirst()
                remainingTargets[gdiDeviceName] = candidates
                result.append((monitor, target))
            }
        }
        return result
    }
}
