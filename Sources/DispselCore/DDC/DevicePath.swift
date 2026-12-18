import Foundation

/// Helpers for Windows monitor device paths
///
/// Example: `\\?\DISPLAY#DEL4123#5&1a2b3c4d&0&UID4352#{e6f07b5f-ee97-4a90-b076-33f57bf4eaa7}`
public enum DevicePath {
    /// Extract the PNP manufacturer ID from a device path
    ///
    /// The ID is the first three letters of the hardware ID that follows `DISPLAY#`
    /// (e.g., `DEL` from `DISPLAY#DEL4123#...`).
    ///
    /// - Parameter path: Monitor device path
    /// - Returns: Uppercased manufacturer ID, or nil if the path has no valid hardware ID
    public static func manufacturerID(from path: String) -> String? {
        let components = path.split(separator: "#", omittingEmptySubsequences: false)

        guard let displayIndex = components.firstIndex(where: { $0.uppercased().hasSuffix("DISPLAY") }),
              displayIndex + 1 < components.count
        else {
            return nil
        }

        let prefix = components[displayIndex + 1].prefix(3).uppercased()
        guard prefix.count == 3, prefix.allSatisfy({ ("A" ... "Z").contains($0) }) else {
            return nil
        }
        return prefix
    }
}
