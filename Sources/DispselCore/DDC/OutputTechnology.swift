import Foundation

/// Names for Windows `DISPLAYCONFIG_VIDEO_OUTPUT_TECHNOLOGY` values,
/// shown as the connection of a display on Windows
enum OutputTechnology {
    /// Connection name for an output technology value
    ///
    /// - Parameter rawValue: `DISPLAYCONFIG_VIDEO_OUTPUT_TECHNOLOGY` value
    /// - Returns: Short connection name (e.g., "HDMI", "DP", "Internal"),
    ///   or "Unknown (0x...)" for values not listed
    static func name(rawValue: Int32) -> String {
        switch rawValue {
        case -1: "Other"
        case 0: "VGA" // HD15
        case 1: "S-Video"
        case 2: "Composite"
        case 3: "Component"
        case 4: "DVI"
        case 5: "HDMI"
        case 6: "LVDS"
        case 8: "D-Jpn"
        case 9: "SDI"
        case 10: "DP" // DISPLAYPORT_EXTERNAL
        case 11: "eDP" // DISPLAYPORT_EMBEDDED
        case 12: "UDI"
        case 13: "UDI (embedded)"
        case 14: "SDTV dongle"
        case 15: "Miracast"
        case 16: "Indirect (wired)"
        case 17: "Indirect (virtual)"
        case 18: "DP (USB tunnel)"
        case Int32(bitPattern: 0x8000_0000): "Internal"
        default: "Unknown (0x\(String(UInt32(bitPattern: rawValue), radix: 16)))"
        }
    }
}
