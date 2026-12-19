# dispsel

A command-line tool for macOS and Windows for switching monitor input sources and controlling monitor's built-in KVM via DDC/CI protocol.

## Features

- Switch monitor input sources (DisplayPort, HDMI, Thunderbolt/USB-C)
- Cycle through multiple input sources
- Control monitor's built-in KVM (USB upstream switching)
- Control display speaker volume
- List all connected displays with their properties
- Select target display by product name, serial number, UUID (macOS) or device path (Windows)
- Send error notifications to macOS Notification Center (macOS only)

## Requirements

- macOS 13.0 or later, or Windows 10 / 11 (x64)
- Swift 6.0 or later (to build from source)
- Displays that support DDC/CI protocol

On Windows, displays connected through DisplayLink, some USB-C docks or DP MST hubs may not support DDC/CI. See [docs/WINDOWS.md](docs/WINDOWS.md) for Windows-specific details.

## Installation

### Homebrew

```bash
brew install dayflower/tap/dispsel
```

### Pre-built Binaries

Download the latest release from the [Releases page](https://github.com/dayflower/dispsel/releases):

- macOS (Apple Silicon): `dispsel-<version>-arm64-apple-darwin.tar.gz`
- Windows (x64): `dispsel-<version>-x86_64-pc-windows-msvc.zip`

The Windows zip contains `dispsel.exe` together with the Swift runtime DLLs it needs, and `THIRD-PARTY-NOTICES.txt` with the licenses of the bundled components. Extract it to a folder and keep the DLLs next to `dispsel.exe`; no administrator rights are required.

### Building from Source

```bash
# Clone the repository
git clone https://github.com/dayflower/dispsel.git
cd dispsel

# Build the project
swift build -c release

# Show where the binary was built
swift build -c release --show-bin-path

# Optionally, copy it to your PATH
cp "$(swift build -c release --show-bin-path)/dispsel" /usr/local/bin/
```

On Windows, install the [Swift toolchain for Windows](https://www.swift.org/install/windows/) (with Visual Studio C++ tools and Windows SDK) and run `swift build -c release`. To run `dispsel.exe` outside the build environment, it needs the Swift runtime DLLs; `.github/scripts/package-windows.ps1` collects them.

## Usage

### List Connected Displays

```bash
dispsel list
```

Output example:

```
[Display #1]
  uuid:            10FF0FFF-0000-0000-7777-333311112222
  manufacturer id: DEL
  product name:    DELL U4025QW
  serial number:   999XX99
  connection:      DP -> DP
  current input:   displayport1 (0x0f)
  volume:          50 (max: 100)
```

On Windows, `uuid` is not shown, `device path` is added and `connection` shows a single value:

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

### Switch Input Source

```bash
# Switch to DisplayPort using keyword
dispsel switch dp

# Switch to HDMI using hex value
dispsel switch 0x17

# Switch to specific display by serial number
dispsel -d 'serialNumber=999XX99' switch hdmi
```

### Cycle Through Input Sources

```bash
# Cycle between DisplayPort, HDMI, and Thunderbolt
dispsel switch next dp,hdmi,thunderbolt

# If current input is dp, switches to hdmi
# If current input is hdmi, switches to thunderbolt
# If current input is thunderbolt, switches back to dp
```

### Switch Built-in KVM

```bash
# Switch monitor's built-in KVM to next upstream port
dispsel kvm next
```

### Set Display Volume

```bash
# Set volume to 50
dispsel volume 50

# Set volume on specific display
dispsel -d 'productNameLike=DELL' volume 75

# Mute (set to 0)
dispsel volume 0
```

## Input Source Keywords

Keywords are case-insensitive:

| VCP Value | Keywords                             |
| --------- | ------------------------------------ |
| 0x0f      | displayport1, displayport, dp1, dp   |
| 0x10      | displayport2, dp2                    |
| 0x11      | hdmi1, hdmi                          |
| 0x12      | hdmi2                                |
| 0x19      | thunderbolt1, usb1, thunderbolt, usb |
| 0x1B      | thunderbolt2, usb2                   |

You can also use hexadecimal (e.g., `0x0f`) or decimal (e.g., `15`) values directly.

## Display Selection

Use the `-d` or `--display` option to select a specific display:

```bash
# Select by UUID (macOS only)
dispsel -d 'uuid=10FF0FFF-0000-0000-7777-333311112222' switch dp

# Select by partial device path (Windows only, case-insensitive)
dispsel -d 'devicePath=UID4352' switch dp

# Select by product name (exact match, case-sensitive)
dispsel -d 'productName=DELL U4025QW' switch hdmi

# Select by partial product name (case-insensitive)
dispsel -d 'productNameLike=U4025QW' switch dp

# Select by serial number (exact match, case-sensitive)
dispsel -d 'serialNumber=99XX99' switch hdmi

# Combine multiple criteria (AND condition)
dispsel -d 'productNameLike=DELL:serialNumber=99XX99' switch dp

# UUID without field name (macOS only)
dispsel -d '10FF0FFF-0000-0000-7777-333311112222' switch hdmi
```

### Display Specifier Criteria

- `uuid`: UUID match (case-insensitive, hyphens optional); macOS only
- `devicePath`: Partial device path match (case-insensitive); Windows only
- `productName`: Exact product name match (case-sensitive)
- `productNameLike`: Partial product name match (case-insensitive)
- `serialNumber`: Exact serial number match (case-sensitive)

Multiple criteria can be joined with `:` (AND condition).

A criterion that is not supported on the platform is an error (e.g. `uuid is not supported on this platform`). The Windows device path identifies the connection (GPU and port), not the monitor; use `serialNumber` to follow a monitor across ports. The device path contains `&`, so quote it in `cmd.exe`.

## Global Options

### Quiet Mode

Suppress all output:

```bash
dispsel -q switch dp
```

### Notification Mode

Send errors to Notification Center instead of stderr (macOS only):

```bash
dispsel -m switch dp
```

Note: `-q` takes precedence over `-m`. On Windows, `-m` is accepted, but errors are printed to stderr.

### Version Information

```bash
dispsel --version
```

## Troubleshooting

On Windows, set the `DISPSEL_DEBUG` environment variable to print each step of display enumeration and the Windows error codes to stderr (PowerShell):

```powershell
$env:DISPSEL_DEBUG = "1"; .\dispsel.exe list
```

## Exit Status Codes

- `0`: Success
- Non-zero: Error occurred

## Disclaimer

**USE AT YOUR OWN RISK**

This tool directly controls monitor hardware via DDC/CI protocol. While DDC/CI is a standard protocol, improper use or unexpected behavior may potentially cause monitor malfunctions or damage. The authors and contributors of this software:

- Provide this software "as is" without any warranty
- Are not responsible for any damage to your hardware
- Do not guarantee compatibility with all monitors
- Recommend testing with non-critical displays first

Always ensure you understand what commands you are sending to your monitor before execution.

## License

See [LICENSE](./LICENSE) file for details.

## Acknowledgments

This project uses the following libraries:

- [AppleSiliconDDC](https://github.com/waydabber/AppleSiliconDDC) - DDC/CI library for macOS, used on macOS only ([MIT License](https://github.com/waydabber/AppleSiliconDDC/blob/main/LICENSE))
- [Swift Argument Parser](https://github.com/apple/swift-argument-parser) - Command-line argument parsing ([Apache License 2.0](https://github.com/apple/swift-argument-parser/blob/main/LICENSE.txt))
