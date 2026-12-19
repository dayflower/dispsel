import Foundation

/// Manager for DDC/CI communication with displays.
///
/// The operations are implemented per platform in extensions:
/// - `enumerateDisplays() throws -> [Display]`
///   (throws `DispselError.noDisplaysFound` if no displays are detected)
/// - `readVCP(display:code:) throws -> (current: UInt16, max: UInt16)`
///   (throws `DispselError.vcpReadFailed` if the read fails)
/// - `writeVCP(display:code:value:) throws`
///   (throws `DispselError.vcpWriteFailed` if the write fails)
public enum DDCManager {}
