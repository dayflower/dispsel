import Testing
@testable import DispselCore

@Suite("List Command Tests")
struct ListCommandTests {
    private final class MockHandle {}

    @Test("macOS display with uuid and both transports")
    func macOSDisplay() {
        let display = Display(
            uuid: "10FF0FFF-0000-0000-7777-333311112222",
            manufacturerID: "DEL",
            productName: "DELL U4025QW",
            serialNumber: "999XX99",
            transportUpstream: "DP",
            transportDownstream: "DP",
            handle: MockHandle(),
        )

        let lines = ListCommand.formatLines(
            number: 1,
            display: display,
            currentInput: InputSourceResolver.fromValue(0x0F),
            volume: (current: 50, max: 100),
        )

        #expect(lines == [
            "[Display #1]",
            "  uuid:            10FF0FFF-0000-0000-7777-333311112222",
            "  manufacturer id: DEL",
            "  product name:    DELL U4025QW",
            "  serial number:   999XX99",
            "  connection:      DP -> DP",
            "  current input:   displayport1 (0x0f)",
            "  volume:          50 (max: 100)",
            "",
        ])
    }

    @Test("Windows display with device path and single connection value")
    func windowsDisplay() {
        let devicePath = #"\\?\DISPLAY#DEL4123#5&1a2b3c4d&0&UID4352#{e6f07b5f-ee97-4a90-b076-33f57bf4eaa7}"#
        let display = Display(
            devicePath: devicePath,
            manufacturerID: "DEL",
            productName: "DELL U4025QW",
            serialNumber: "999XX99",
            transportUpstream: "DP",
            handle: MockHandle(),
        )

        let lines = ListCommand.formatLines(
            number: 2,
            display: display,
            currentInput: InputSourceResolver.fromValue(0x0F),
            volume: (current: 50, max: 100),
        )

        #expect(lines == [
            "[Display #2]",
            "  manufacturer id: DEL",
            "  product name:    DELL U4025QW",
            "  serial number:   999XX99",
            "  device path:     \(devicePath)",
            "  connection:      DP",
            "  current input:   displayport1 (0x0f)",
            "  volume:          50 (max: 100)",
            "",
        ])
    }

    @Test("Unavailable values are omitted")
    func unavailableValuesOmitted() {
        let display = Display(
            uuid: "UUID1",
            manufacturerID: "DEL",
            productName: "DELL Monitor",
            serialNumber: "",
            handle: MockHandle(),
        )

        let lines = ListCommand.formatLines(number: 1, display: display, currentInput: nil, volume: nil)

        #expect(lines == [
            "[Display #1]",
            "  uuid:            UUID1",
            "  manufacturer id: DEL",
            "  product name:    DELL Monitor",
            "  serial number:   ",
            "",
        ])
    }
}
