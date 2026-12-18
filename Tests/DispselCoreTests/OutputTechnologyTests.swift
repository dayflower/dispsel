import Testing
@testable import DispselCore

@Suite("Output Technology Tests")
struct OutputTechnologyTests {
    @Test("Common connections")
    func commonConnections() {
        #expect(OutputTechnology.name(rawValue: 5) == "HDMI")
        #expect(OutputTechnology.name(rawValue: 10) == "DP")
        #expect(OutputTechnology.name(rawValue: 4) == "DVI")
        #expect(OutputTechnology.name(rawValue: 0) == "VGA")
    }

    @Test("Internal connection (0x80000000)")
    func internalConnection() {
        #expect(OutputTechnology.name(rawValue: Int32(bitPattern: 0x8000_0000)) == "Internal")
    }

    @Test("Other (-1)")
    func otherConnection() {
        #expect(OutputTechnology.name(rawValue: -1) == "Other")
    }

    @Test("Unknown values show the raw value")
    func unknownConnection() {
        #expect(OutputTechnology.name(rawValue: 7) == "Unknown (0x7)")
        #expect(OutputTechnology.name(rawValue: 0x40) == "Unknown (0x40)")
    }
}
