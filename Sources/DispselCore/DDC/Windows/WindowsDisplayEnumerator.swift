#if os(Windows)
import CWinDisplay
import WinSDK

/// Enumerates displays on Windows
///
/// 1. `EnumDisplayMonitors` collects the `HMONITOR`s.
/// 2. For each `HMONITOR`, `GetMonitorInfoW` gives the GDI device name and
///    `GetPhysicalMonitorsFromHMONITOR` the physical monitor handles.
/// 3. `QueryDisplayConfig` gives the active paths; for each path, the source GDI
///    device name and the target's friendly name, output technology and device path.
/// 4. The EDID of each target is read from its device registry key.
/// 5. Physical monitors and targets are paired by GDI device name (see `MonitorPairing`).
enum WindowsDisplayEnumerator {
    /// A DisplayConfig target of an active path
    struct Target {
        let friendlyName: String
        let devicePath: String
        let outputTechnology: Int32
    }

    /// Enumerate displays in `EnumDisplayMonitors` order
    static func enumerate() -> [Display] {
        let monitors = displayMonitors().compactMap { hMonitor in
            gdiDeviceName(of: hMonitor).map { name in
                (gdiDeviceName: name, physicalMonitors: physicalMonitors(of: hMonitor))
            }
        }

        let pairs = MonitorPairing.pair(monitors: monitors, targets: activeTargets())
        return pairs.map { makeDisplay(monitor: $0.monitor, target: $0.target) }
    }

    /// Build a display from a physical monitor and its DisplayConfig target
    private static func makeDisplay(monitor: PhysicalMonitorHandle, target: Target?) -> Display {
        guard let target else {
            // No DisplayConfig target: no device path, so no EDID either
            return Display(
                manufacturerID: "",
                productName: monitor.description,
                serialNumber: "",
                handle: monitor,
            )
        }

        let edid = EDIDRegistryReader.readEDID(devicePath: target.devicePath).flatMap(EDIDParser.parse)
        let properties = DisplayProperties.resolve(
            edid: edid,
            devicePath: target.devicePath,
            friendlyName: target.friendlyName,
        )

        return Display(
            devicePath: target.devicePath,
            manufacturerID: properties.manufacturerID,
            productName: properties.productName,
            serialNumber: properties.serialNumber,
            transportUpstream: OutputTechnology.name(rawValue: target.outputTechnology),
            handle: monitor,
        )
    }

    // MARK: - Monitors (GDI and Monitor Configuration API)

    /// All display monitors, in `EnumDisplayMonitors` order
    private static func displayMonitors() -> [HMONITOR] {
        var monitors: [HMONITOR] = []
        withUnsafeMutablePointer(to: &monitors) { list in
            _ = EnumDisplayMonitors(nil, nil, { hMonitor, _, _, lParam -> WindowsBool in
                guard let hMonitor,
                      let list = UnsafeMutablePointer<[HMONITOR]>(bitPattern: Int(lParam))
                else {
                    return true
                }
                list.pointee.append(hMonitor)
                return true
            }, LPARAM(Int(bitPattern: list)))
        }
        return monitors
    }

    /// GDI device name of a monitor (e.g., `\\.\DISPLAY1`)
    private static func gdiDeviceName(of hMonitor: HMONITOR) -> String? {
        var info = MONITORINFOEXW()

        // MONITORINFOEXW starts with MONITORINFO (an anonymous member in C),
        // so it is passed and its cbSize set through a MONITORINFO pointer.
        let found = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: MONITORINFO.self, capacity: 1) { base in
                base.pointee.cbSize = DWORD(MemoryLayout<MONITORINFOEXW>.stride)
                return GetMonitorInfoW(hMonitor, base)
            }
        }
        guard found.boolValue else { return nil }

        return WideString.decode(info.szDevice)
    }

    /// Physical monitors of a monitor; empty if they cannot be obtained
    private static func physicalMonitors(of hMonitor: HMONITOR) -> [PhysicalMonitorHandle] {
        // CWinDisplay declares the HMONITOR parameters as HANDLE
        let monitorHandle = UnsafeMutableRawPointer(hMonitor)

        var count: DWORD = 0
        guard GetNumberOfPhysicalMonitorsFromHMONITOR(monitorHandle, &count).boolValue, count > 0 else {
            return []
        }

        var monitors = [PHYSICAL_MONITOR](repeating: PHYSICAL_MONITOR(), count: Int(count))
        guard GetPhysicalMonitorsFromHMONITOR(monitorHandle, count, &monitors).boolValue else {
            return []
        }

        // Wrap every handle right away, so each one is destroyed even if it is not used
        return monitors.compactMap { monitor in
            guard let handle = monitor.hPhysicalMonitor else { return nil }
            return PhysicalMonitorHandle(
                handle: handle,
                description: WideString.decode(monitor.szPhysicalMonitorDescription),
            )
        }
    }

    // MARK: - Targets (DisplayConfig API)

    /// Targets of the active display paths, with the GDI device name of each path's source
    private static func activeTargets() -> [(gdiDeviceName: String, target: Target)] {
        activePaths().compactMap { path in
            guard let gdiDeviceName = sourceGDIDeviceName(of: path),
                  let target = targetInfo(of: path)
            else {
                return nil
            }
            return (gdiDeviceName: gdiDeviceName, target: target)
        }
    }

    /// Active display paths from `QueryDisplayConfig`
    private static func activePaths() -> [DISPLAYCONFIG_PATH_INFO] {
        let flags = UINT32(QDC_ONLY_ACTIVE_PATHS)

        // The configuration may change between the two calls; retry on ERROR_INSUFFICIENT_BUFFER
        while true {
            var pathCount: UINT32 = 0
            var modeCount: UINT32 = 0
            guard GetDisplayConfigBufferSizes(flags, &pathCount, &modeCount) == LONG(ERROR_SUCCESS) else {
                return []
            }

            var paths = [DISPLAYCONFIG_PATH_INFO](repeating: DISPLAYCONFIG_PATH_INFO(), count: Int(pathCount))
            var modes = [DISPLAYCONFIG_MODE_INFO](repeating: DISPLAYCONFIG_MODE_INFO(), count: Int(modeCount))
            let status = QueryDisplayConfig(flags, &pathCount, &paths, &modeCount, &modes, nil)

            if status == LONG(ERROR_SUCCESS) {
                return Array(paths.prefix(Int(pathCount)))
            }
            if status != LONG(ERROR_INSUFFICIENT_BUFFER) {
                return []
            }
        }
    }

    /// GDI device name of a path's source (matches `MONITORINFOEXW.szDevice`)
    private static func sourceGDIDeviceName(of path: DISPLAYCONFIG_PATH_INFO) -> String? {
        var source = DISPLAYCONFIG_SOURCE_DEVICE_NAME()
        source.header.type = DISPLAYCONFIG_DEVICE_INFO_GET_SOURCE_NAME
        source.header.size = UINT32(MemoryLayout<DISPLAYCONFIG_SOURCE_DEVICE_NAME>.stride)
        source.header.adapterId = path.sourceInfo.adapterId
        source.header.id = path.sourceInfo.id

        guard getDeviceInfo(&source) else { return nil }
        return WideString.decode(source.viewGdiDeviceName)
    }

    /// Friendly name, device path and output technology of a path's target
    private static func targetInfo(of path: DISPLAYCONFIG_PATH_INFO) -> Target? {
        var target = DISPLAYCONFIG_TARGET_DEVICE_NAME()
        target.header.type = DISPLAYCONFIG_DEVICE_INFO_GET_TARGET_NAME
        target.header.size = UINT32(MemoryLayout<DISPLAYCONFIG_TARGET_DEVICE_NAME>.stride)
        target.header.adapterId = path.targetInfo.adapterId
        target.header.id = path.targetInfo.id

        guard getDeviceInfo(&target) else { return nil }

        let devicePath = WideString.decode(target.monitorDevicePath)
        guard !devicePath.isEmpty else { return nil }

        return Target(
            friendlyName: WideString.decode(target.monitorFriendlyDeviceName),
            devicePath: devicePath,
            outputTechnology: Int32(truncatingIfNeeded: target.outputTechnology.rawValue),
        )
    }

    /// Call `DisplayConfigGetDeviceInfo` on a request structure that starts with
    /// `DISPLAYCONFIG_DEVICE_INFO_HEADER`
    ///
    /// The whole structure is passed through its header pointer, because the API
    /// writes the reply after the header.
    private static func getDeviceInfo<Request>(_ request: inout Request) -> Bool {
        withUnsafeMutablePointer(to: &request) { pointer in
            pointer.withMemoryRebound(to: DISPLAYCONFIG_DEVICE_INFO_HEADER.self, capacity: 1) { header in
                DisplayConfigGetDeviceInfo(header) == LONG(ERROR_SUCCESS)
            }
        }
    }
}
#endif
