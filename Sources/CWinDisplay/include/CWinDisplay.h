// Declarations from the Windows SDK that the WinSDK Swift module does not expose:
// - Monitor Configuration API (dxva2.dll): physical monitor handles and VCP read/write
// - SetupAPI (setupapi.dll): device interface and device registry key access
//
// The SDK headers themselves (physicalmonitorenumerationapi.h,
// lowlevelmonitorconfigurationapi.h, setupapi.h) are not included: they pull in
// further headers (d3d9.h, devpropdef.h, ...) that conflict with the WinSDK
// module when built as a Clang module. Only what dispsel uses is declared here,
// matching the SDK declarations; everything else comes from <windows.h>.
//
// Handle types declared in windef.h and winreg.h (HMONITOR, HWND, HKEY) are not
// visible here when built as a Clang module, so parameters and results of those
// types are declared with the ABI-equivalent HANDLE, and REGSAM as DWORD.
// The Swift side converts between them.
#ifndef CWINDISPLAY_H
#define CWINDISPLAY_H

#ifdef _WIN32
#include <windows.h>
#include <guiddef.h>

// MARK: - physicalmonitorenumerationapi.h

#define PHYSICAL_MONITOR_DESCRIPTION_SIZE 128

#pragma pack(push, 1)
typedef struct _PHYSICAL_MONITOR {
    HANDLE hPhysicalMonitor;
    WCHAR szPhysicalMonitorDescription[PHYSICAL_MONITOR_DESCRIPTION_SIZE];
} PHYSICAL_MONITOR, *LPPHYSICAL_MONITOR;
#pragma pack(pop)

// hMonitor: HMONITOR
BOOL WINAPI GetNumberOfPhysicalMonitorsFromHMONITOR(
    HANDLE hMonitor,
    LPDWORD pdwNumberOfPhysicalMonitors);

// hMonitor: HMONITOR
BOOL WINAPI GetPhysicalMonitorsFromHMONITOR(
    HANDLE hMonitor,
    DWORD dwPhysicalMonitorArraySize,
    LPPHYSICAL_MONITOR pPhysicalMonitorArray);

BOOL WINAPI DestroyPhysicalMonitor(HANDLE hMonitor);

// MARK: - lowlevelmonitorconfigurationapi.h

typedef enum _MC_VCP_CODE_TYPE {
    MC_MOMENTARY,
    MC_SET_PARAMETER
} MC_VCP_CODE_TYPE, *LPMC_VCP_CODE_TYPE;

BOOL WINAPI GetVCPFeatureAndVCPFeatureReply(
    HANDLE hMonitor,
    BYTE bVCPCode,
    LPMC_VCP_CODE_TYPE pvct,
    LPDWORD pdwCurrentValue,
    LPDWORD pdwMaximumValue);

BOOL WINAPI SetVCPFeature(HANDLE hMonitor, BYTE bVCPCode, DWORD dwNewValue);

// MARK: - setupapi.h

typedef PVOID HDEVINFO;

typedef struct _SP_DEVINFO_DATA {
    DWORD cbSize;
    GUID ClassGuid;
    DWORD DevInst;
    ULONG_PTR Reserved;
} SP_DEVINFO_DATA, *PSP_DEVINFO_DATA;

typedef struct _SP_DEVICE_INTERFACE_DATA {
    DWORD cbSize;
    GUID InterfaceClassGuid;
    DWORD Flags;
    ULONG_PTR Reserved;
} SP_DEVICE_INTERFACE_DATA, *PSP_DEVICE_INTERFACE_DATA;

typedef struct _SP_DEVICE_INTERFACE_DETAIL_DATA_W {
    DWORD cbSize;
    WCHAR DevicePath[ANYSIZE_ARRAY];
} SP_DEVICE_INTERFACE_DETAIL_DATA_W, *PSP_DEVICE_INTERFACE_DETAIL_DATA_W;

#define DICS_FLAG_GLOBAL 0x00000001
#define DIREG_DEV 0x00000001

// hwndParent: HWND
HDEVINFO WINAPI SetupDiCreateDeviceInfoList(const GUID *ClassGuid, HANDLE hwndParent);

BOOL WINAPI SetupDiDestroyDeviceInfoList(HDEVINFO DeviceInfoSet);

BOOL WINAPI SetupDiOpenDeviceInterfaceW(
    HDEVINFO DeviceInfoSet,
    PCWSTR DevicePath,
    DWORD OpenFlags,
    PSP_DEVICE_INTERFACE_DATA DeviceInterfaceData);

BOOL WINAPI SetupDiGetDeviceInterfaceDetailW(
    HDEVINFO DeviceInfoSet,
    PSP_DEVICE_INTERFACE_DATA DeviceInterfaceData,
    PSP_DEVICE_INTERFACE_DETAIL_DATA_W DeviceInterfaceDetailData,
    DWORD DeviceInterfaceDetailDataSize,
    PDWORD RequiredSize,
    PSP_DEVINFO_DATA DeviceInfoData);

// Returns HKEY; samDesired: REGSAM
HANDLE WINAPI SetupDiOpenDevRegKey(
    HDEVINFO DeviceInfoSet,
    PSP_DEVINFO_DATA DeviceInfoData,
    DWORD Scope,
    DWORD HwProfile,
    DWORD KeyType,
    DWORD samDesired);

#endif /* _WIN32 */

#endif /* CWINDISPLAY_H */
