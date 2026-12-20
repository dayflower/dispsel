import Foundation

/// Display properties read from an EDID
public struct EDIDInfo: Equatable, Sendable {
    /// PNP manufacturer ID (e.g., "DEL")
    public let manufacturerID: String?
    /// Monitor name (display descriptor tag 0xFC)
    public let monitorName: String?
    /// Alphanumeric serial number (display descriptor tag 0xFF)
    public let serialNumber: String?
}

/// Parser for the 128-byte EDID base block
public enum EDIDParser {
    /// Fixed EDID header pattern
    static let header: [UInt8] = [0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x00]

    /// Size of the EDID base block
    static let baseBlockSize = 128

    /// Offsets of the four 18-byte descriptor blocks
    static let descriptorOffsets = [54, 72, 90, 108]

    /// Size of a descriptor block
    static let descriptorSize = 18

    /// Display descriptor tag for the monitor name
    static let monitorNameTag: UInt8 = 0xFC

    /// Display descriptor tag for the alphanumeric serial number
    static let serialNumberTag: UInt8 = 0xFF

    /// Parse display properties from EDID bytes
    ///
    /// Only the base block is used. The header is checked; the checksum is not.
    ///
    /// - Parameter edid: EDID bytes (at least 128 bytes)
    /// - Returns: Parsed properties, or nil if the data is too short or the header is invalid
    public static func parse(_ edid: [UInt8]) -> EDIDInfo? {
        guard edid.count >= baseBlockSize,
              Array(edid[0 ..< header.count]) == header
        else {
            return nil
        }

        return EDIDInfo(
            manufacturerID: manufacturerID(high: edid[8], low: edid[9]),
            monitorName: descriptorText(in: edid, tag: monitorNameTag),
            serialNumber: descriptorText(in: edid, tag: serialNumberTag),
        )
    }

    /// Decode the PNP manufacturer ID from EDID bytes 8-9
    ///
    /// The big-endian 16-bit value holds three 5-bit letters ('A' = 1)
    /// in bits 14-10, 9-5 and 4-0.
    static func manufacturerID(high: UInt8, low: UInt8) -> String? {
        let word = (UInt16(high) << 8) | UInt16(low)
        let codes = [(word >> 10) & 0x1F, (word >> 5) & 0x1F, word & 0x1F]

        guard codes.allSatisfy({ (1 ... 26).contains($0) }) else {
            return nil
        }

        let scalars = codes.compactMap { Unicode.Scalar(UInt8(ascii: "A") + UInt8($0) - 1) }
        return String(String.UnicodeScalarView(scalars))
    }

    /// Find the text of the first display descriptor with the given tag
    ///
    /// A descriptor block is a display descriptor if its first two bytes are 0x00 0x00;
    /// byte 3 is the tag and bytes 5-17 hold up to 13 bytes of text,
    /// terminated by 0x0A and padded with 0x20.
    static func descriptorText(in edid: [UInt8], tag: UInt8) -> String? {
        for offset in descriptorOffsets {
            let block = edid[offset ..< offset + descriptorSize]
            let start = block.startIndex

            guard block[start] == 0x00, block[start + 1] == 0x00, block[start + 3] == tag else {
                continue
            }

            let textBytes = block[(start + 5)...].prefix { $0 != 0x0A }
            let text = String(decoding: textBytes, as: Unicode.ASCII.self)
                .trimmingCharacters(in: .whitespaces)
            return text.isEmpty ? nil : text
        }
        return nil
    }
}
