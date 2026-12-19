import Testing
@testable import DispselCore

@Suite("EDID Parser Tests")
struct EDIDParserTests {
    /// A descriptor block to put into a sample EDID
    struct Descriptor {
        let tag: UInt8
        let text: String
    }

    /// Build a 128-byte EDID base block
    /// - Parameters:
    ///   - manufacturer: Bytes 8-9 (default: "DEL")
    ///   - descriptors: Display descriptors, placed from offset 54 onward
    ///   - header: EDID header bytes
    static func makeEDID(
        manufacturer: (UInt8, UInt8) = (0x10, 0xAC),
        descriptors: [Descriptor] = [],
        header: [UInt8] = EDIDParser.header,
    ) -> [UInt8] {
        var edid = [UInt8](repeating: 0, count: 128)
        edid.replaceSubrange(0 ..< 8, with: header)
        edid[8] = manufacturer.0
        edid[9] = manufacturer.1

        // Fill every descriptor slot with a detailed timing descriptor
        // (non-zero first bytes), so it is not taken as a display descriptor.
        for offset in EDIDParser.descriptorOffsets {
            edid[offset] = 0x01
            edid[offset + 1] = 0x1D
        }

        for (slot, descriptor) in descriptors.enumerated() {
            let offset = EDIDParser.descriptorOffsets[slot]
            var block: [UInt8] = [0x00, 0x00, 0x00, descriptor.tag, 0x00]
            var text = Array(descriptor.text.utf8.prefix(13))
            if text.count < 13 {
                text.append(0x0A)
            }
            while text.count < 13 {
                text.append(0x20)
            }
            block += text
            edid.replaceSubrange(offset ..< offset + 18, with: block)
        }
        return edid
    }

    @Test("Parse manufacturer ID, monitor name and serial number")
    func parseAllFields() throws {
        let edid = Self.makeEDID(descriptors: [
            Descriptor(tag: 0xFF, text: "999XX99"),
            Descriptor(tag: 0xFC, text: "DELL U4025QW"),
        ])

        let info = try #require(EDIDParser.parse(edid))
        #expect(info.manufacturerID == "DEL")
        #expect(info.monitorName == "DELL U4025QW")
        #expect(info.serialNumber == "999XX99")
    }

    @Test("Decode other manufacturer IDs")
    func otherManufacturerIDs() {
        // "SAM" = 19, 1, 13 -> 0x4C2D
        #expect(EDIDParser.manufacturerID(high: 0x4C, low: 0x2D) == "SAM")
        // "GSM" = 7, 19, 13 -> 0x1E6D
        #expect(EDIDParser.manufacturerID(high: 0x1E, low: 0x6D) == "GSM")
    }

    @Test("Invalid manufacturer letters give nil")
    func invalidManufacturerID() throws {
        let edid = Self.makeEDID(manufacturer: (0x00, 0x00))
        let info = try #require(EDIDParser.parse(edid))
        #expect(info.manufacturerID == nil)
    }

    @Test("13-character text without terminator")
    func fullLengthText() throws {
        let edid = Self.makeEDID(descriptors: [Descriptor(tag: 0xFC, text: "ABCDEFGHIJKLM")])
        let info = try #require(EDIDParser.parse(edid))
        #expect(info.monitorName == "ABCDEFGHIJKLM")
    }

    @Test("Surrounding spaces are trimmed")
    func trimmedText() throws {
        let edid = Self.makeEDID(descriptors: [Descriptor(tag: 0xFF, text: " SN123 ")])
        let info = try #require(EDIDParser.parse(edid))
        #expect(info.serialNumber == "SN123")
    }

    @Test("Missing descriptors give nil")
    func missingDescriptors() throws {
        let edid = Self.makeEDID()
        let info = try #require(EDIDParser.parse(edid))
        #expect(info.manufacturerID == "DEL")
        #expect(info.monitorName == nil)
        #expect(info.serialNumber == nil)
    }

    @Test("Empty descriptor text gives nil")
    func emptyDescriptorText() throws {
        let edid = Self.makeEDID(descriptors: [Descriptor(tag: 0xFF, text: "")])
        let info = try #require(EDIDParser.parse(edid))
        #expect(info.serialNumber == nil)
    }

    @Test("First descriptor with the tag wins")
    func firstDescriptorWins() throws {
        let edid = Self.makeEDID(descriptors: [
            Descriptor(tag: 0xFC, text: "FIRST"),
            Descriptor(tag: 0xFC, text: "SECOND"),
        ])
        let info = try #require(EDIDParser.parse(edid))
        #expect(info.monitorName == "FIRST")
    }

    @Test("Descriptor in the last slot is found")
    func lastSlot() throws {
        let edid = Self.makeEDID(descriptors: [
            Descriptor(tag: 0xFD, text: ""),
            Descriptor(tag: 0xFD, text: ""),
            Descriptor(tag: 0xFD, text: ""),
            Descriptor(tag: 0xFF, text: "LASTSLOT"),
        ])
        let info = try #require(EDIDParser.parse(edid))
        #expect(info.serialNumber == "LASTSLOT")
    }

    @Test("Invalid header gives nil")
    func invalidHeader() {
        let edid = Self.makeEDID(header: [0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
        #expect(EDIDParser.parse(edid) == nil)
    }

    @Test("Short data gives nil")
    func shortData() {
        let edid = Array(Self.makeEDID().prefix(127))
        #expect(EDIDParser.parse(edid) == nil)
        #expect(EDIDParser.parse([]) == nil)
    }

    @Test("Extension blocks are ignored")
    func extensionBlocks() throws {
        let edid = Self.makeEDID(descriptors: [Descriptor(tag: 0xFC, text: "BASE")])
            + [UInt8](repeating: 0xFF, count: 128)
        let info = try #require(EDIDParser.parse(edid))
        #expect(info.monitorName == "BASE")
    }
}
