#if os(Windows)
import CWinDisplay
import Foundation
import WinSDK

public extension DDCManager {
    /// Enumerate all connected displays
    /// - Throws: DispselError.noDisplaysFound if no displays are detected
    /// - Returns: Array of Display objects
    static func enumerateDisplays() throws -> [Display] {
        let displays = WindowsDisplayEnumerator.enumerate()

        guard !displays.isEmpty else {
            throw DispselError.noDisplaysFound
        }
        return displays
    }

    /// Read a VCP code value from a display
    /// - Parameters:
    ///   - display: Target display
    ///   - code: VCP code to read
    /// - Throws: DispselError.vcpReadFailed if read operation fails
    /// - Returns: Tuple of (current value, maximum value), truncated to UInt16
    static func readVCP(display: Display, code: UInt8) throws -> (current: UInt16, max: UInt16) {
        guard let monitor = display.handle as? PhysicalMonitorHandle else {
            throw DispselError.vcpReadFailed(code: code)
        }

        var current: DWORD = 0
        var maximum: DWORD = 0
        guard GetVCPFeatureAndVCPFeatureReply(monitor.handle, BYTE(code), nil, &current, &maximum) else {
            DebugLog.log("GetVCPFeatureAndVCPFeatureReply(0x\(String(code, radix: 16))) failed (error \(GetLastError()))")
            throw DispselError.vcpReadFailed(code: code)
        }

        return (UInt16(truncatingIfNeeded: current), UInt16(truncatingIfNeeded: maximum))
    }

    /// Write a value to a VCP code on a display
    /// - Parameters:
    ///   - display: Target display
    ///   - code: VCP code to write
    ///   - value: Value to write
    /// - Throws: DispselError.vcpWriteFailed if write operation fails
    static func writeVCP(display: Display, code: UInt8, value: UInt16) throws {
        guard let monitor = display.handle as? PhysicalMonitorHandle else {
            throw DispselError.vcpWriteFailed(code: code, value: value)
        }
        guard SetVCPFeature(monitor.handle, BYTE(code), DWORD(value)) else {
            DebugLog.log("SetVCPFeature(0x\(String(code, radix: 16))) failed (error \(GetLastError()))")
            throw DispselError.vcpWriteFailed(code: code, value: value)
        }
    }
}
#endif
