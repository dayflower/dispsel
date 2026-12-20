import Foundation

/// Helpers for UTF-16 strings in fixed-size C arrays (`WCHAR name[N]`),
/// which Swift imports as tuples
enum WideString {
    /// Decode a NUL-terminated UTF-16 string stored in a fixed-size array
    ///
    /// - Parameter array: Imported C array of UTF-16 code units (a tuple of `UInt16`)
    /// - Returns: Decoded string up to the first NUL (or the whole array if there is none)
    static func decode<T>(_ array: T) -> String {
        withUnsafeBytes(of: array) { raw in
            let units = raw.bindMemory(to: UInt16.self)
            let length = units.firstIndex(of: 0) ?? units.count
            return String(decoding: units[..<length], as: UTF16.self)
        }
    }
}
