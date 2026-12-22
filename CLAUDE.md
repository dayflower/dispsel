# dispsel - Development Guide

This file provides guidance to Claude Code when working on the dispsel project.

## Project Overview

`dispsel` is a command-line tool for macOS and Windows for switching monitor input sources and controlling monitor's built-in KVM via DDC/CI protocol.

- **Language**: Swift
- **Target Platforms**: macOS (Apple Silicon and Intel), Windows 10 / 11 (x64)
- **Build System**: Swift Package Manager
- **DDC/CI**: [AppleSiliconDDC](https://github.com/waydabber/AppleSiliconDDC) on macOS; Monitor Configuration API (`dxva2`) on Windows
- **Windows specification**: [docs/WINDOWS.md](docs/WINDOWS.md)

## Architecture Guidelines

### Code Organization

- Keep command-line interface logic separate from DDC/CI communication logic
- Use Swift's argument parsing capabilities for CLI (consider Swift Argument Parser)
- Implement display specifier matching as a separate, testable module
- Implement input source keyword resolution as a separate, testable module

### Error Handling

- Use Swift's error handling mechanisms (`throws`, `try`, `catch`)
- Provide clear error messages that help users understand what went wrong
- Return appropriate exit status codes (0 for success, non-zero for errors)
- Handle cases where displays don't support requested VCP codes gracefully

### Display Selection Logic

When implementing display selection (`-d, --display` option):

1. Parse display specifier into criteria (uuid, productName, productNameLike, serialNumber, devicePath) and reject criteria not supported on the platform (`uuid` on Windows, `devicePath` on macOS) before querying displays
2. Query all displays with `DDCManager.enumerateDisplays()`
3. Filter displays based on criteria (AND condition for multiple criteria)
4. Handle error/warning cases:
   - Error if no matching display found
   - Warning if multiple matches found (use first one)
   - Error if no displays found when no specifier provided
   - Use first display if multiple found when no specifier provided

### Input Source Handling

- Maintain a keyword-to-value mapping table as specified in SPEC.md
- Support case-insensitive keyword matching
- Support hexadecimal (0x prefix) and decimal number formats
- Validate keywords but not VCP values (write directly to VCP)

### Output Formatting

Follow the exact output formats specified in [SPEC.md](docs/SPEC.md):

- Info messages for target display selection
- Success messages for switch operations
- List command output format
- Respect `-q` (quiet) and `-m/--notification` options

## Development Workflow

### Building

```bash
swift build
```

### Testing

- Write unit tests for:
  - Display specifier parsing and matching
  - Input source keyword resolution
  - Command-line argument parsing
- Keep platform-independent logic (EDID parsing, matching, formatting, Windows helper logic) in shared code so it can be unit-tested on macOS
- CI runs build and tests on macOS and Windows; the Windows job uploads a `dispsel-windows-x86_64` artifact that runs without the Swift toolchain
- Manual testing should be performed with actual displays when possible
- On Windows, `DISPSEL_DEBUG=1` prints display enumeration diagnostics to stderr

### Dependencies

- AppleSiliconDDC: For DDC/CI communication on macOS (macOS-only dependency)
- `CWinDisplay`: C target declaring the Windows Monitor Configuration API and SetupAPI (Windows only)
- Swift Argument Parser for CLI argument handling
- swift-testing from the toolchain (not a package dependency)

### GitHub Actions

- Actions are locked to commits, including transitive ones, in `.github/workflows/actions.lock`; never edit it by hand
- After changing any `uses:`, run `gh actions-lock` (`gh extension install github/gh-actions-lock`) and commit the workflow and the lockfile together
- Use full version tags in `uses:` (e.g. `@v4.4.0`, not `@v4`)
- To update an action, change its tag and rerun `gh actions-lock`; there is no Dependabot, so check for new versions manually
- CI fails when the lockfile is out of sync. If a locked tag moved upstream, find out why before relocking

## Implementation Priorities

1. Core DDC/CI communication (using AppleSiliconDDC)
2. Display enumeration and selection
3. Basic `switch` command with input source specifiers
4. `list` command for display information
5. `switch next` command for cycling inputs
6. `kvm next` command for KVM switching
7. Global options (`-q`, `-m`, `-d`, `--version`)
8. Error handling and user feedback

## Code Style

- Follow Swift standard naming conventions
- Use meaningful variable and function names
- Add comments for complex logic, especially DDC/CI protocol details
- Keep functions focused and single-purpose

## Important Considerations

### DDC/CI Protocol

- VCP code 0x60: Input source selection
- VCP code 0xE7: KVM next (write 0xff00)
- The tool writes directly to VCP without validation

### Platform-Specific

- macOS and Windows share one codebase; platform-specific code is guarded with `#if os(macOS)` / `#if os(Windows)` (`DDCManager+macOS.swift`, `DDCManager+Windows.swift`, `DDC/Windows/`)
- Keep the macOS behavior unchanged when changing Windows code
- Works with both Apple Silicon and Intel Macs via AppleSiliconDDC
- On Windows, physical monitor handles may be NULL (0) and are still valid

### User Experience

- Provide clear feedback about what operation is being performed
- Show which display is being targeted
- Handle common error cases gracefully (no displays, unsupported operations)
- Support scripting use cases (quiet mode, exit codes)

## References

- Full specification: [docs/SPEC.md](docs/SPEC.md)
- AppleSiliconDDC: https://github.com/waydabber/AppleSiliconDDC
- VESA DDC/CI specification for VCP codes
