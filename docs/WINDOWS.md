# dispsel - Windows Support

This document describes the requirements and specification for running `dispsel` on Windows. Anything not mentioned here follows [SPEC.md](SPEC.md) unchanged.

## Goals

- Provide the same subcommands on Windows as on macOS: `list`, `switch`, `switch next`, `kvm next`, `volume`
- Provide the same display properties as on macOS (manufacturer ID, product name, serial number), read from the monitor's EDID
- Keep a single Swift codebase; only the DDC/CI backend, display enumeration and a few output details are platform-specific
- Keep the macOS behavior exactly as it is today

## Non-Goals (initial release)

- Producing a UUID compatible with the macOS `uuid` value
- Toast notifications for `-m, --notification`
- Displays whose driver path does not support DDC/CI (e.g. DisplayLink, some USB-C docks and DP MST hubs)

## Requirements

- **Platform**: Windows 10 / 11 (x64; arm64 if the Swift toolchain supports it)
- **Language**: Swift 6.0 or later (official Windows toolchain; CI uses 6.4.4)
- **Build Requirements**: Swift toolchain for Windows and Visual Studio Build Tools (C++ tools and Windows SDK)
- **Build Command**: `swift build`
- **Privileges**: none (no administrator rights required)
- **Windows APIs**:
  - Monitor Configuration API (`dxva2.dll`): physical monitor handles and VCP read/write
  - GDI monitor API (`user32.dll`): `EnumDisplayMonitors` and `GetMonitorInfoW`
  - DisplayConfig API (`user32.dll`): friendly name, output technology and device path of each monitor
  - SetupAPI (`setupapi.dll`) and the registry API (`advapi32.dll`): the EDID stored for each monitor's device

## Display Information

On Windows, display properties come from the following sources.

| Property         | macOS (current)     | Windows                                                                                           |
| ---------------- | ------------------- | ------------------------------------------------------------------------------------------------- |
| `uuid`           | ioreg `EDID UUID`   | Not available                                                                                     |
| `manufacturerID` | AppleSiliconDDC     | EDID bytes 8-9 (PNP ID, e.g. `DEL`)                                                               |
| `productName`    | AppleSiliconDDC     | EDID display descriptor with tag `0xFC` (monitor name)                                            |
| `serialNumber`   | AppleSiliconDDC     | EDID display descriptor with tag `0xFF` (alphanumeric serial number)                              |
| `devicePath`     | Not available       | `monitorDevicePath` from `DISPLAYCONFIG_TARGET_DEVICE_NAME`                                        |
| connection       | upstream/downstream | `outputTechnology` from `DISPLAYCONFIG_TARGET_DEVICE_NAME` (see [Connection](#connection))       |

### EDID

Windows stores the EDID of each monitor in the registry when the monitor is connected:

```
HKLM\SYSTEM\CurrentControlSet\Enum\DISPLAY\<model>\<instance>\Device Parameters\EDID
```

dispsel does not search this registry tree directly, because it also keeps EDIDs of monitors that were connected in the past. Instead, it opens the device registry key from the device path of each active monitor, so the EDID always belongs to the monitor being enumerated.

The EDID is parsed as follows (only the 128-byte base block is used):

- **Manufacturer ID**: bytes 8-9, three 5-bit letters (`'A'` = 1), big-endian
- **Display descriptors**: four 18-byte blocks at offsets 54, 72, 90 and 108. A block is a display descriptor if its first two bytes are `0x00 0x00`; byte 3 is the tag.
  - Tag `0xFC`: monitor name
  - Tag `0xFF`: alphanumeric serial number
  - The text is up to 13 bytes, terminated by `0x0A` and padded with `0x20`; it is trimmed
- The EDID header (`00 FF FF FF FF FF FF 00`) is checked; the checksum is not

The EDID parser does not depend on the platform and lives in `DispselCore`, so it can be unit-tested on macOS.

### Fallbacks

When the EDID cannot be read (e.g. remote desktop sessions or virtual displays) or a field is missing from it:

| Property         | Fallback                                                         |
| ---------------- | ---------------------------------------------------------------- |
| `manufacturerID` | Taken from the device path (e.g. `DEL` from `DISPLAY#DEL4123#...`) |
| `productName`    | `monitorFriendlyDeviceName` from `DISPLAYCONFIG_TARGET_DEVICE_NAME` |
| `serialNumber`   | Empty string (same as a monitor without a serial on macOS)       |

A physical monitor without a matching DisplayConfig target (see [Windows Display Enumeration](#windows-display-enumeration)) has no device path and no EDID. It is listed with the description from the Monitor Configuration API (often `Generic PnP Monitor`) as its product name, an empty manufacturer ID and serial number, and no `device path` or `connection` line.

### Connection

The `connection` value is the name of the `DISPLAYCONFIG_VIDEO_OUTPUT_TECHNOLOGY` value:

| Value                    | Name                 |
| ------------------------ | -------------------- |
| `OTHER` (-1)             | `Other`              |
| `HD15` (0)               | `VGA`                |
| `SVIDEO` (1)             | `S-Video`            |
| `COMPOSITE_VIDEO` (2)    | `Composite`          |
| `COMPONENT_VIDEO` (3)    | `Component`          |
| `DVI` (4)                | `DVI`                |
| `HDMI` (5)               | `HDMI`               |
| `LVDS` (6)               | `LVDS`               |
| `D_JPN` (8)              | `D-Jpn`              |
| `SDI` (9)                | `SDI`                |
| `DISPLAYPORT_EXTERNAL` (10) | `DP`              |
| `DISPLAYPORT_EMBEDDED` (11) | `eDP`             |
| `UDI_EXTERNAL` (12)      | `UDI`                |
| `UDI_EMBEDDED` (13)      | `UDI (embedded)`     |
| `SDTVDONGLE` (14)        | `SDTV dongle`        |
| `MIRACAST` (15)          | `Miracast`           |
| `INDIRECT_WIRED` (16)    | `Indirect (wired)`   |
| `INDIRECT_VIRTUAL` (17)  | `Indirect (virtual)` |
| `DISPLAYPORT_USB_TUNNEL` (18) | `DP (USB tunnel)` |
| `INTERNAL` (0x80000000)  | `Internal`           |
| Other values             | `Unknown (0x...)`    |

### Device Path

Example:

```
\\?\DISPLAY#DEL4123#5&1a2b3c4d&0&UID4352#{e6f07b5f-ee97-4a90-b076-33f57bf4eaa7}
```

The device path identifies the connection (GPU and output port), not the monitor itself. It stays the same as long as the monitor stays connected to the same port, but it may change when the monitor is moved to another port or dock, or when the GPU driver is reinstalled. Use `serialNumber` to follow a monitor regardless of where it is connected.

### Display Order

When no `-d` is given, the first display is used. On Windows, displays are listed in the order returned by `EnumDisplayMonitors`, and for each `HMONITOR` in the order returned by `GetPhysicalMonitorsFromHMONITOR`. No sorting is applied.

## Display Specifiers

`productName`, `productNameLike` and `serialNumber` work the same as on macOS.

### `devicePath` (Windows only)

- Device path partial match
- Case-insensitive
- Example: `-d 'devicePath=UID4352'`
- Can be combined with other criteria using `:` (AND condition): `-d 'productNameLike=U4025QW:devicePath=UID4352'`
- The device path contains no `:` or `=`, so it does not conflict with the specifier syntax. It does contain `&`, so it must be quoted in `cmd.exe`.

On macOS, using `devicePath` is an error: `devicePath is not supported on this platform`.

### `uuid` (not supported on Windows)

- `uuid=...`: error `uuid is not supported on this platform`
- A value without a field name (which is treated as `uuid`): same error

Unsupported specifiers are rejected before any display is queried, so the user gets a clear message instead of "no matching display".

## Output

### Target Info Message

Same format as on macOS:

```
Target: (DEL) DELL U4025QW 999XX99
```

### list

```
[Display #1]
  manufacturer id: DEL
  product name:    DELL U4025QW
  serial number:   999XX99
  device path:     \\?\DISPLAY#DEL4123#5&1a2b3c4d&0&UID4352#{e6f07b5f-ee97-4a90-b076-33f57bf4eaa7}
  connection:      DP
  current input:   displayport1 (0x0f)
  volume:          50 (max: 100)
```

- The `uuid` line is not printed
- `device path` is printed on Windows only
- `connection` shows a single value (the output technology, see [Connection](#connection))
- `current input` and `volume` behave as on macOS (omitted if the VCP read fails)

The macOS output is unchanged.

### Notification Mode (`-m, --notification`)

On Windows, the option is accepted, but error messages are printed to stderr as if the option were not given. Toast notifications may be added later.

## VCP Operations

VCP codes and values are the same on both platforms.

| Operation    | VCP code | Windows API                                         |
| ------------ | -------- | --------------------------------------------------- |
| Input source | `0x60`   | `GetVCPFeatureAndVCPFeatureReply` / `SetVCPFeature` |
| Volume       | `0x62`   | `GetVCPFeatureAndVCPFeatureReply` / `SetVCPFeature` |
| KVM next     | `0xE7`   | `SetVCPFeature` with `0xff00`                       |

The `DWORD` values from Windows are truncated to `UInt16` to match the existing interface.

## Diagnostics

Setting the `DISPSEL_DEBUG` environment variable (to any value) prints each step of display enumeration to stderr, prefixed with `[debug]`: the structure sizes passed to Windows APIs, the monitors and physical monitors found, the DisplayConfig paths, whether the EDID was read, and the `GetLastError` code of any failing call (including VCP read/write). Normal output is unchanged.

```powershell
$env:DISPSEL_DEBUG = "1"; dispsel list
```

## Implementation Design

### Platform Separation

- `Package.swift`
  - Depend on `AppleSiliconDDC` only on macOS (`condition: .when(platforms: [.macOS])`)
  - Link `dxva2`, `setupapi`, `user32` and `advapi32` only on Windows
  - A small C target, `CWinDisplay`, depended on only on Windows, declares the Monitor Configuration API and SetupAPI (see below)
  - The test target uses the swift-testing bundled with the toolchain, not the swift-testing package: building the package from source on Windows fails when the MSVC STL on the machine requires a newer Clang than the toolchain's
- `DDCManager` keeps its current static API (`enumerateDisplays`, `readVCP`, `writeVCP`); the implementation is split into `#if os(macOS)` and `#if os(Windows)` files
- `Display`
  - Holds a platform-specific handle (`IOAVService` on macOS, `PhysicalMonitorHandle` on Windows: a class wrapping the physical monitor `HANDLE` that calls `DestroyPhysicalMonitor` in `deinit`)
  - `uuid` becomes optional; `devicePath` is added as optional
- Shared helpers (unit-tested on macOS):
  - `EDIDParser`: manufacturer ID, monitor name and serial number from EDID bytes
  - `DevicePath`: manufacturer ID from a device path (fallback)
  - `DisplayProperties.resolve`: applies the [fallbacks](#fallbacks)
  - `OutputTechnology`: [connection](#connection) names
  - `WideString`: decodes fixed-size `WCHAR` arrays
  - `MonitorPairing`: pairs physical monitors with DisplayConfig targets
- `DisplaySpecifier` / `DisplayMatcher`: add the `devicePath` criterion and the per-platform support check (`DisplaySpecifier.validate(for:)`, called from the CLI before any display is queried)
- `OutputFormatter`: guard `UserNotifications` with `#if canImport(UserNotifications)`
- Commands, input source resolution and CLI parsing are shared; the help text differs per platform (no `uuid` on Windows, `devicePath` added)

### CWinDisplay

The Windows SDK headers for the Monitor Configuration API and SetupAPI are not exposed by the `WinSDK` Swift module. Including them from a C target does not work either: they pull in further headers (`d3d9.h`, `devpropdef.h`, ...) that conflict with the `WinSDK` Clang module. `CWinDisplay.h` therefore includes only `<windows.h>` and `<guiddef.h>` and declares just what dispsel uses, matching the SDK declarations.

Types declared in `windef.h` and `winreg.h` (`HMONITOR`, `HWND`, `HKEY`) are not visible in that module either, so parameters and results of those types are declared with the ABI-equivalent `HANDLE`, and `REGSAM` as `DWORD`. The Swift code converts between them.

### Windows Display Enumeration

1. `EnumDisplayMonitors` to collect `HMONITOR`s
2. For each `HMONITOR`:
   - `GetMonitorInfoW` (`MONITORINFOEXW`) to get the GDI device name (e.g. `\\.\DISPLAY1`)
   - `GetPhysicalMonitorsFromHMONITOR` to get physical monitor handles. A handle is an identifier, not a pointer, and 0 (NULL) is a valid handle (often the first monitor), so it is never checked for NULL.
3. `QueryDisplayConfig` (`QDC_ONLY_ACTIVE_PATHS`), then for each path:
   - `DISPLAYCONFIG_SOURCE_DEVICE_NAME` to get `viewGdiDeviceName`, matched against step 2
   - `DISPLAYCONFIG_TARGET_DEVICE_NAME` to get the friendly name, output technology and device path
4. For each device path, read the EDID:
   - `SetupDiCreateDeviceInfoList` and `SetupDiOpenDeviceInterfaceW` with the device path
   - `SetupDiGetDeviceInterfaceDetailW` to get the `SP_DEVINFO_DATA` of the device that owns the interface
   - `SetupDiOpenDevRegKey` (`DICS_FLAG_GLOBAL`, `DIREG_DEV`, `KEY_READ`)
   - `RegQueryValueExW` for the `EDID` value, then `RegCloseKey` and `SetupDiDestroyDeviceInfoList`
5. Parse the EDID with `EDIDParser`, apply the fallbacks, and build `[Display]`; throw `noDisplaysFound` if empty

Physical monitors and DisplayConfig targets are paired by GDI device name. When one `HMONITOR` has several physical monitors (mirroring), they are paired with the targets of the same source in order. This is a best-effort mapping. Physical monitors without a target are kept (see [Fallbacks](#fallbacks)); targets without a physical monitor are dropped.

## Testing

- Unit tests (shared, run on macOS and Windows):
  - `EDIDParser` with sample EDIDs: manufacturer ID, monitor name, serial number, missing descriptors, invalid header, short data
  - `devicePath` parsing and matching
  - Unsupported-specifier errors per platform
  - Manufacturer ID extraction from device paths and the other fallbacks
  - Connection names, `WCHAR` array decoding and monitor pairing
  - `list` formatting with and without `uuid` / `device path`
- Manual tests on a real Windows machine with actual monitors (DP and HDMI), including two monitors of the same model. Compare `serial number` and `product name` with the values shown by `dispsel list` on macOS for the same monitors.

## Build and Distribution

- CI (`.github/workflows/ci.yml`): `macos-15` and `windows-latest` jobs run `swift build -c release` and `swift test`. The Windows job sets up Swift with `compnerd/gha-setup-swift` and uploads the package below as the `dispsel-windows-x86_64` artifact (kept for 14 days), so a build can be tried without installing the toolchain.
- Package (`.github/scripts/package-windows.ps1`): `dispsel.exe`, `LICENSE` and `THIRD-PARTY-NOTICES.txt`, with the DLLs it depends on. Dependencies are followed recursively with `dumpbin /dependents`, and only DLLs found in the Swift runtime directory are copied (Swift runtime, Foundation, ICU and the Visual C++ runtime). Static linking is not used.
- Package check (`.github/scripts/check-windows-package.ps1`): runs `dispsel.exe --version`, `--help` and `list` with the Swift toolchain removed from `PATH`.
- Release (`.github/workflows/release.yml`): the `build-windows` job adds `dispsel-<version>-x86_64-pc-windows-msvc.zip` to the GitHub Release created by the macOS job.
- Distribution channel: Scoop bucket and/or winget manifest (Homebrew stays macOS-only). Not done yet.
- Third-party notices (`.github/windows/THIRD-PARTY-NOTICES.txt`): the components in the package (Swift runtime, Foundation, Dispatch, ICU, Swift Argument Parser and the Visual C++ runtime) with their license texts. It is generated by `.github/windows/generate-third-party-notices.sh` from the upstream license files at the versions used by CI; regenerate it when the Swift version changes. Packaging fails if a bundled DLL is not listed in it.

## Phases

1. Refactor: separate macOS-specific code without behavior changes; macOS build and tests pass
2. Shared changes: `EDIDParser`, optional `uuid`, `devicePath` specifier, platform support check, output formatting
3. Windows backend: enumeration via Monitor Configuration API and DisplayConfig API, EDID via SetupAPI, VCP read/write
4. CI and release packaging for Windows
5. Documentation: README and SPEC.md links to this document

## Decisions

- Display properties on Windows are read from the EDID stored in the registry, opened through the device path of each active monitor.
- The field name is `devicePath`, following the camelCase convention of the existing fields.
- `uuid` is not supported on Windows. A value without a field name is an error (it is treated as `uuid`); it is not reinterpreted as `devicePath`.
- `serialNumber` uses only the alphanumeric serial (`0xFF` descriptor), as on macOS. It does not fall back to the numeric serial in bytes 12-15.
- The notification option is `-m, --notification`, as implemented on macOS.
- The Monitor Configuration API and SetupAPI are declared in `CWinDisplay` instead of including the SDK headers.
- Physical monitor handles are not checked for NULL.
