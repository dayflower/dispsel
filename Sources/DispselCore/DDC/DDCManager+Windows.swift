#if os(Windows)
import Foundation

// Placeholder until the Windows backend (Monitor Configuration API,
// DisplayConfig API and SetupAPI) is implemented. See docs/WINDOWS.md.
public extension DDCManager {
    static func enumerateDisplays() throws -> [Display] {
        throw DispselError.noDisplaysFound
    }

    static func readVCP(display _: Display, code: UInt8) throws -> (current: UInt16, max: UInt16) {
        throw DispselError.vcpReadFailed(code: code)
    }

    static func writeVCP(display _: Display, code: UInt8, value: UInt16) throws {
        throw DispselError.vcpWriteFailed(code: code, value: value)
    }
}
#endif
