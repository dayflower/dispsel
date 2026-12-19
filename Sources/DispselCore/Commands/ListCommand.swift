import Foundation

/// Lists all connected displays with their properties
public struct ListCommand: Command {
    public init() {}

    public func execute(options _: GlobalOptions, formatter: OutputFormatter) throws {
        let displays = try DDCManager.enumerateDisplays()

        for (index, display) in displays.enumerated() {
            // Read current input source
            // (nil if VCP read fails: display may not support input source query)
            let currentInput = try? InputSourceResolver.fromValue(
                DDCManager.readVCP(display: display, code: VCPCode.inputSource.rawValue).current,
            )

            // Read current volume
            // (nil if VCP read fails: display may not support volume control)
            let volume = try? DDCManager.readVCP(display: display, code: VCPCode.volume.rawValue)

            let lines = Self.formatLines(
                number: index + 1,
                display: display,
                currentInput: currentInput,
                volume: volume,
            )
            for line in lines {
                formatter.printInfo(line)
            }
        }
    }

    /// Format the output lines for one display
    ///
    /// Lines for values that are not available are omitted.
    ///
    /// - Parameters:
    ///   - number: 1-based display number
    ///   - display: Display to describe
    ///   - currentInput: Current input source, or nil if it could not be read
    ///   - volume: Current and maximum volume, or nil if it could not be read
    /// - Returns: Output lines, ending with an empty line
    static func formatLines(
        number: Int,
        display: Display,
        currentInput: InputSource?,
        volume: (current: UInt16, max: UInt16)?,
    ) -> [String] {
        var lines = ["[Display #\(number)]"]

        if let uuid = display.uuid {
            lines.append("  uuid:            \(uuid)")
        }
        lines.append("  manufacturer id: \(display.manufacturerID)")
        lines.append("  product name:    \(display.productName)")
        lines.append("  serial number:   \(display.serialNumber)")
        if let devicePath = display.devicePath {
            lines.append("  device path:     \(devicePath)")
        }

        if let upstream = display.transportUpstream {
            if let downstream = display.transportDownstream {
                lines.append("  connection:      \(upstream) -> \(downstream)")
            } else {
                lines.append("  connection:      \(upstream)")
            }
        }

        if let currentInput {
            lines.append("  current input:   \(currentInput.formatted)")
        }
        if let volume {
            lines.append("  volume:          \(volume.current) (max: \(volume.max))")
        }

        lines.append("")
        return lines
    }
}
