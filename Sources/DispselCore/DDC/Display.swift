import Foundation

/// Represents a physical display device
public struct Display {
    /// Unique identifier (EDID UUID); available on macOS only
    public let uuid: String?
    /// Monitor device path; available on Windows only
    public let devicePath: String?
    /// Manufacturer identifier (e.g., "DEL" for Dell)
    public let manufacturerID: String
    /// Product name
    public let productName: String
    /// Alphanumeric serial number
    public let serialNumber: String
    /// Upstream transport type (e.g., "DP", "HDMI").
    /// On Windows this is the output technology of the connection.
    public let transportUpstream: String?
    /// Downstream transport type; available on macOS only
    public let transportDownstream: String?
    /// Platform-specific handle for DDC communication.
    /// On macOS this is the display's IOAVService.
    let handle: AnyObject

    init(
        uuid: String? = nil,
        devicePath: String? = nil,
        manufacturerID: String,
        productName: String,
        serialNumber: String,
        transportUpstream: String? = nil,
        transportDownstream: String? = nil,
        handle: AnyObject,
    ) {
        self.uuid = uuid
        self.devicePath = devicePath
        self.manufacturerID = manufacturerID
        self.productName = productName
        self.serialNumber = serialNumber
        self.transportUpstream = transportUpstream
        self.transportDownstream = transportDownstream
        self.handle = handle
    }

    /// Formatted display name for output
    /// Format: "(manufacturerID) productName serialNumber"
    public var displayName: String {
        "(\(manufacturerID)) \(productName) \(serialNumber)"
    }
}

/// Identifying properties of a display, resolved from its EDID with fallbacks
struct DisplayProperties: Equatable {
    let manufacturerID: String
    let productName: String
    let serialNumber: String

    /// Resolve display properties for a monitor enumerated on Windows
    ///
    /// Values from the EDID are preferred. When the EDID is unavailable or a field is missing:
    /// - manufacturer ID: taken from the device path (empty if not found)
    /// - product name: the friendly name from DisplayConfig
    /// - serial number: empty string
    ///
    /// - Parameters:
    ///   - edid: Parsed EDID, or nil if it could not be read
    ///   - devicePath: Monitor device path
    ///   - friendlyName: Monitor friendly device name from DisplayConfig
    static func resolve(edid: EDIDInfo?, devicePath: String, friendlyName: String) -> DisplayProperties {
        DisplayProperties(
            manufacturerID: edid?.manufacturerID ?? DevicePath.manufacturerID(from: devicePath) ?? "",
            productName: edid?.monitorName ?? friendlyName,
            serialNumber: edid?.serialNumber ?? "",
        )
    }
}
