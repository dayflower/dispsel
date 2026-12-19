#if os(Windows)
import CWinDisplay
import WinSDK

/// Reads the EDID that Windows stores in a monitor's device registry key
///
/// The key is opened from the device path of an active monitor, so the EDID
/// always belongs to that monitor (the `Enum\DISPLAY` tree also keeps EDIDs
/// of monitors connected in the past).
enum EDIDRegistryReader {
    /// `KEY_READ` (`STANDARD_RIGHTS_READ | KEY_QUERY_VALUE | KEY_ENUMERATE_SUB_KEYS | KEY_NOTIFY`),
    /// written out because the macro is not imported into Swift reliably
    private static let keyRead: DWORD = 0x0002_0019

    /// Read the EDID of the monitor with the given device path
    ///
    /// - Parameter devicePath: Monitor device path from `DISPLAYCONFIG_TARGET_DEVICE_NAME`
    /// - Returns: EDID bytes, or nil if any step fails
    static func readEDID(devicePath: String) -> [UInt8]? {
        guard let deviceInfoSet = SetupDiCreateDeviceInfoList(nil, nil),
              deviceInfoSet != INVALID_HANDLE_VALUE
        else {
            DebugLog.log("SetupDiCreateDeviceInfoList failed (error \(GetLastError()))")
            return nil
        }
        defer { SetupDiDestroyDeviceInfoList(deviceInfoSet) }

        // Open the monitor's device interface from its path
        var interfaceData = SP_DEVICE_INTERFACE_DATA()
        interfaceData.cbSize = DWORD(MemoryLayout<SP_DEVICE_INTERFACE_DATA>.stride)
        let opened = devicePath.withCString(encodedAs: UTF16.self) { path in
            SetupDiOpenDeviceInterfaceW(deviceInfoSet, path, 0, &interfaceData)
        }
        guard opened else {
            DebugLog.log("SetupDiOpenDeviceInterfaceW failed (error \(GetLastError()))")
            return nil
        }

        // Get the device (devnode) that owns the interface
        guard var deviceInfoData = findDeviceInfoData(deviceInfoSet: deviceInfoSet, interfaceData: &interfaceData) else {
            DebugLog.log("SetupDiGetDeviceInterfaceDetailW failed (error \(GetLastError()))")
            return nil
        }

        // Open the device's hardware registry key ("Device Parameters")
        // CWinDisplay declares the HKEY result as HANDLE
        guard let keyHandle = SetupDiOpenDevRegKey(
            deviceInfoSet,
            &deviceInfoData,
            DWORD(DICS_FLAG_GLOBAL),
            0,
            DWORD(DIREG_DEV),
            keyRead,
        ), keyHandle != INVALID_HANDLE_VALUE
        else {
            DebugLog.log("SetupDiOpenDevRegKey failed (error \(GetLastError()))")
            return nil
        }
        let key = unsafeBitCast(keyHandle, to: HKEY.self)
        defer { RegCloseKey(key) }

        let edid = queryBinaryValue(key: key, name: "EDID")
        if edid == nil {
            DebugLog.log("RegQueryValueExW for EDID failed")
        }
        return edid
    }

    /// Get the `SP_DEVINFO_DATA` of the device that owns a device interface
    private static func findDeviceInfoData(
        deviceInfoSet: HDEVINFO,
        interfaceData: inout SP_DEVICE_INTERFACE_DATA,
    ) -> SP_DEVINFO_DATA? {
        // First call: get the size of the interface detail data
        var requiredSize: DWORD = 0
        _ = SetupDiGetDeviceInterfaceDetailW(deviceInfoSet, &interfaceData, nil, 0, &requiredSize, nil)
        guard requiredSize > 0 else { return nil }

        let detailLayout = MemoryLayout<SP_DEVICE_INTERFACE_DETAIL_DATA_W>.self
        let buffer = UnsafeMutableRawPointer.allocate(
            byteCount: max(Int(requiredSize), detailLayout.stride),
            alignment: detailLayout.alignment,
        )
        defer { buffer.deallocate() }

        let detail = buffer.bindMemory(to: SP_DEVICE_INTERFACE_DETAIL_DATA_W.self, capacity: 1)
        // cbSize is the size of the fixed part of the structure (sizeof in C)
        detail.pointee.cbSize = DWORD(detailLayout.stride)

        var deviceInfoData = SP_DEVINFO_DATA()
        deviceInfoData.cbSize = DWORD(MemoryLayout<SP_DEVINFO_DATA>.stride)

        // Second call: fill the detail data and the device info data
        guard SetupDiGetDeviceInterfaceDetailW(
            deviceInfoSet,
            &interfaceData,
            detail,
            requiredSize,
            nil,
            &deviceInfoData,
        ) else {
            return nil
        }
        return deviceInfoData
    }

    /// Read a binary (`REG_BINARY`) value from a registry key
    private static func queryBinaryValue(key: HKEY, name: String) -> [UInt8]? {
        name.withCString(encodedAs: UTF16.self) { valueName -> [UInt8]? in
            var size: DWORD = 0
            guard RegQueryValueExW(key, valueName, nil, nil, nil, &size) == LONG(ERROR_SUCCESS),
                  size > 0
            else {
                return nil
            }

            var data = [UInt8](repeating: 0, count: Int(size))
            guard RegQueryValueExW(key, valueName, nil, nil, &data, &size) == LONG(ERROR_SUCCESS) else {
                return nil
            }
            return Array(data.prefix(Int(size)))
        }
    }
}
#endif
