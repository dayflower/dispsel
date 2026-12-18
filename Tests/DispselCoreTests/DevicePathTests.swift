import Testing
@testable import DispselCore

@Suite("Device Path Tests")
struct DevicePathTests {
    static let samplePath = #"\\?\DISPLAY#DEL4123#5&1a2b3c4d&0&UID4352#{e6f07b5f-ee97-4a90-b076-33f57bf4eaa7}"#

    // MARK: - Manufacturer ID Extraction

    @Test("Extract manufacturer ID from device path")
    func manufacturerIDFromPath() {
        #expect(DevicePath.manufacturerID(from: Self.samplePath) == "DEL")
    }

    @Test("Manufacturer ID is uppercased")
    func manufacturerIDUppercased() {
        #expect(DevicePath.manufacturerID(from: #"\\?\display#gsm5b7f#1&2&UID1#{guid}"#) == "GSM")
    }

    @Test("Path without DISPLAY component gives nil")
    func noDisplayComponent() {
        #expect(DevicePath.manufacturerID(from: #"\\?\USB#VID_1234#serial#{guid}"#) == nil)
    }

    @Test("Hardware ID not starting with three letters gives nil")
    func invalidHardwareID() {
        #expect(DevicePath.manufacturerID(from: #"\\?\DISPLAY#D1L4123#x#{guid}"#) == nil)
        #expect(DevicePath.manufacturerID(from: #"\\?\DISPLAY#DE#x#{guid}"#) == nil)
        #expect(DevicePath.manufacturerID(from: #"\\?\DISPLAY"#) == nil)
        #expect(DevicePath.manufacturerID(from: "") == nil)
    }

    // MARK: - Display Property Fallbacks

    @Test("EDID values are preferred")
    func edidPreferred() {
        let edid = EDIDInfo(manufacturerID: "DEL", monitorName: "DELL U4025QW", serialNumber: "999XX99")
        let properties = DisplayProperties.resolve(
            edid: edid,
            devicePath: #"\\?\DISPLAY#ABC4123#x#{guid}"#,
            friendlyName: "Friendly",
        )
        #expect(properties == DisplayProperties(
            manufacturerID: "DEL",
            productName: "DELL U4025QW",
            serialNumber: "999XX99",
        ))
    }

    @Test("Fallbacks are used without EDID")
    func fallbacksWithoutEDID() {
        let properties = DisplayProperties.resolve(
            edid: nil,
            devicePath: Self.samplePath,
            friendlyName: "DELL U4025QW",
        )
        #expect(properties == DisplayProperties(
            manufacturerID: "DEL",
            productName: "DELL U4025QW",
            serialNumber: "",
        ))
    }

    @Test("Fallbacks are used for missing EDID fields")
    func fallbacksForMissingFields() {
        let edid = EDIDInfo(manufacturerID: nil, monitorName: nil, serialNumber: nil)
        let properties = DisplayProperties.resolve(
            edid: edid,
            devicePath: "invalid",
            friendlyName: "Generic PnP Monitor",
        )
        #expect(properties == DisplayProperties(
            manufacturerID: "",
            productName: "Generic PnP Monitor",
            serialNumber: "",
        ))
    }
}
