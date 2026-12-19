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
        logStructureSizes()

        let hMonitors = displayMonitors()
        DebugLog.log("EnumDisplayMonitors: \(hMonitors.count) monitor(s)")

        let monitors = hMonitors.enumerated().compactMap { index, hMonitor in
            gdiDeviceName(of: hMonitor, index: index).map { name in
                (gdiDeviceName: name, physicalMonitors: physicalMonitors(of: hMonitor, gdiDeviceName: name))
            }
        }

        let targets = activeTargets()
        let pairs = MonitorPairing.pair(monitors: monitors, targets: targets)
        DebugLog.log("Paired \(pairs.count) physical monitor(s) with \(targets.count) target(s)")
        return pairs.map { makeDisplay(monitor: $0.monitor, target: $0.target) }
    }

    /// Log the sizes of the structures passed to Windows APIs, to spot layout mismatches
    private static func logStructureSizes() {
        DebugLog.log(
            "Structure sizes: MONITORINFOEXW=\(MemoryLayout<MONITORINFOEXW>.stride) (expected 104), "
                + "PHYSICAL_MONITOR=\(MemoryLayout<PHYSICAL_MONITOR>.stride) (expected 264), "
                + "DISPLAYCONFIG_SOURCE_DEVICE_NAME=\(MemoryLayout<DISPLAYCONFIG_SOURCE_DEVICE_NAME>.stride) (expected 84), "
                + "DISPLAYCONFIG_TARGET_DEVICE_NAME=\(MemoryLayout<DISPLAYCONFIG_TARGET_DEVICE_NAME>.stride) (expected 420)",
        )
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

        let edidBytes = EDIDRegistryReader.readEDID(devicePath: target.devicePath)
        let edid = edidBytes.flatMap(EDIDParser.parse)
        DebugLog.log(
            "EDID for \(target.devicePath): "
                + (edidBytes.map { "\($0.count) bytes, " + (edid == nil ? "invalid" : "parsed") } ?? "not read"),
        )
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
            _ = EnumDisplayMonitors(nil, nil, { hMonitor, _, _, lParam in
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
    private static func gdiDeviceName(of hMonitor: HMONITOR, index: Int) -> String? {
        var info = MONITORINFOEXW()

        // MONITORINFOEXW starts with MONITORINFO (an anonymous member in C),
        // so it is passed and its cbSize set through a MONITORINFO pointer.
        let found = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: MONITORINFO.self, capacity: 1) { base in
                base.pointee.cbSize = DWORD(MemoryLayout<MONITORINFOEXW>.stride)
                return GetMonitorInfoW(hMonitor, base)
            }
        }
        guard found else {
            DebugLog.log("Monitor #\(index): GetMonitorInfoW failed (error \(GetLastError()))")
            return nil
        }

        let name = WideString.decode(info.szDevice)
        DebugLog.log("Monitor #\(index): GDI device name \(name)")
        return name
    }

    /// Physical monitors of a monitor; empty if they cannot be obtained
    private static func physicalMonitors(of hMonitor: HMONITOR, gdiDeviceName: String) -> [PhysicalMonitorHandle] {
        // CWinDisplay declares the HMONITOR parameters as HANDLE
        let monitorHandle = UnsafeMutableRawPointer(hMonitor)

        var count: DWORD = 0
        guard GetNumberOfPhysicalMonitorsFromHMONITOR(monitorHandle, &count) else {
            DebugLog.log("\(gdiDeviceName): GetNumberOfPhysicalMonitorsFromHMONITOR failed (error \(GetLastError()))")
            return []
        }
        DebugLog.log("\(gdiDeviceName): \(count) physical monitor(s)")
        guard count > 0 else { return [] }

        var monitors = [PHYSICAL_MONITOR](repeating: PHYSICAL_MONITOR(), count: Int(count))
        guard GetPhysicalMonitorsFromHMONITOR(monitorHandle, count, &monitors) else {
            DebugLog.log("\(gdiDeviceName): GetPhysicalMonitorsFromHMONITOR failed (error \(GetLastError()))")
            return []
        }

        // Wrap every handle right away, so each one is destroyed even if it is not used
        // The handle is not checked for NULL: 0 is a valid physical monitor handle.
        return monitors.map { monitor in
            let description = WideString.decode(monitor.szPhysicalMonitorDescription)
            let handleValue = UInt(bitPattern: monitor.hPhysicalMonitor)
            DebugLog.log("\(gdiDeviceName): physical monitor \"\(description)\" (handle 0x\(String(handleValue, radix: 16)))")
            return PhysicalMonitorHandle(handle: monitor.hPhysicalMonitor, description: description)
        }
    }

    // MARK: - Targets (DisplayConfig API)

    /// Targets of the active display paths, with the GDI device name of each path's source
    private static func activeTargets() -> [(gdiDeviceName: String, target: Target)] {
        let paths = activePaths()
        DebugLog.log("QueryDisplayConfig: \(paths.count) active path(s)")

        return paths.enumerated().compactMap { index, path in
            guard let gdiDeviceName = sourceGDIDeviceName(of: path) else {
                DebugLog.log("Path #\(index): source device name not available")
                return nil
            }
            guard let target = targetInfo(of: path) else {
                DebugLog.log("Path #\(index) (\(gdiDeviceName)): target device name not available")
                return nil
            }
            DebugLog.log(
                "Path #\(index) (\(gdiDeviceName)): \"\(target.friendlyName)\", "
                    + "\(OutputTechnology.name(rawValue: target.outputTechnology)), \(target.devicePath)",
            )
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
            let sizeStatus = GetDisplayConfigBufferSizes(flags, &pathCount, &modeCount)
            guard sizeStatus == LONG(ERROR_SUCCESS) else {
                DebugLog.log("GetDisplayConfigBufferSizes failed (status \(sizeStatus))")
                return []
            }

            var paths = [DISPLAYCONFIG_PATH_INFO](repeating: DISPLAYCONFIG_PATH_INFO(), count: Int(pathCount))
            var modes = [DISPLAYCONFIG_MODE_INFO](repeating: DISPLAYCONFIG_MODE_INFO(), count: Int(modeCount))
            let status = QueryDisplayConfig(flags, &pathCount, &paths, &modeCount, &modes, nil)

            if status == LONG(ERROR_SUCCESS) {
                return Array(paths.prefix(Int(pathCount)))
            }
            if status != LONG(ERROR_INSUFFICIENT_BUFFER) {
                DebugLog.log("QueryDisplayConfig failed (status \(status))")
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
