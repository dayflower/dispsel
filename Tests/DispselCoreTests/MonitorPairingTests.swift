import Testing
@testable import DispselCore

@Suite("Monitor Pairing Tests")
struct MonitorPairingTests {
    @Test("One physical monitor per HMONITOR")
    func onePerMonitor() {
        let result = MonitorPairing.pair(
            monitors: [
                (gdiDeviceName: #"\\.\DISPLAY1"#, physicalMonitors: ["pm1"]),
                (gdiDeviceName: #"\\.\DISPLAY2"#, physicalMonitors: ["pm2"]),
            ],
            targets: [
                (gdiDeviceName: #"\\.\DISPLAY2"#, target: "t2"),
                (gdiDeviceName: #"\\.\DISPLAY1"#, target: "t1"),
            ],
        )

        #expect(result.map(\.monitor) == ["pm1", "pm2"])
        #expect(result.map(\.target) == ["t1", "t2"])
    }

    @Test("Mirrored monitors are paired in order")
    func mirrored() {
        let result = MonitorPairing.pair(
            monitors: [(gdiDeviceName: #"\\.\DISPLAY1"#, physicalMonitors: ["pmA", "pmB"])],
            targets: [
                (gdiDeviceName: #"\\.\DISPLAY1"#, target: "tA"),
                (gdiDeviceName: #"\\.\DISPLAY1"#, target: "tB"),
            ],
        )

        #expect(result.map(\.monitor) == ["pmA", "pmB"])
        #expect(result.map(\.target) == ["tA", "tB"])
    }

    @Test("Physical monitors without a target are kept")
    func missingTarget() {
        let result = MonitorPairing.pair(
            monitors: [
                (gdiDeviceName: #"\\.\DISPLAY1"#, physicalMonitors: ["pm1", "pm1b"]),
                (gdiDeviceName: #"\\.\DISPLAY3"#, physicalMonitors: ["pm3"]),
            ],
            targets: [(gdiDeviceName: #"\\.\DISPLAY1"#, target: "t1")],
        )

        #expect(result.map(\.monitor) == ["pm1", "pm1b", "pm3"])
        #expect(result.map(\.target) == ["t1", nil, nil])
    }

    @Test("Targets without a physical monitor are dropped")
    func extraTargets() {
        let result = MonitorPairing.pair(
            monitors: [(gdiDeviceName: #"\\.\DISPLAY1"#, physicalMonitors: ["pm1"])],
            targets: [
                (gdiDeviceName: #"\\.\DISPLAY1"#, target: "t1"),
                (gdiDeviceName: #"\\.\DISPLAY1"#, target: "t1b"),
                (gdiDeviceName: #"\\.\DISPLAY2"#, target: "t2"),
            ],
        )

        #expect(result.map(\.monitor) == ["pm1"])
        #expect(result.map(\.target) == ["t1"])
    }
}
