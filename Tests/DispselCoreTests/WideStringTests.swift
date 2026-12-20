import Testing
@testable import DispselCore

@Suite("Wide String Tests")
struct WideStringTests {
    /// Build a fixed-size array of 8 UTF-16 code units, as Swift imports `WCHAR name[8]`
    static func makeArray(_ text: String) -> (UInt16, UInt16, UInt16, UInt16, UInt16, UInt16, UInt16, UInt16) {
        var units = Array(text.utf16.prefix(8))
        units += [UInt16](repeating: 0, count: 8 - units.count)
        return (units[0], units[1], units[2], units[3], units[4], units[5], units[6], units[7])
    }

    @Test("Decode up to the NUL terminator")
    func nulTerminated() {
        #expect(WideString.decode(Self.makeArray("DISPLAY")) == "DISPLAY")
        #expect(WideString.decode(Self.makeArray("DP")) == "DP")
    }

    @Test("Decode a full array without terminator")
    func fullArray() {
        #expect(WideString.decode(Self.makeArray("ABCDEFGH")) == "ABCDEFGH")
    }

    @Test("Decode an empty string")
    func empty() {
        #expect(WideString.decode(Self.makeArray("")) == "")
    }

    @Test("Decode non-ASCII characters")
    func nonASCII() {
        #expect(WideString.decode(Self.makeArray("モニター")) == "モニター")
    }
}
