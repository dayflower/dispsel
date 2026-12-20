import ArgumentParser
import DispselCore
import Foundation

// MARK: - Platform-specific help text

#if os(Windows)
private let toolAbstract = "CLI tool for switching monitor input sources via DDC/CI"
private let displaySpecifierHelp = """
  productName=<NAME>  Match by exact product name (case-sensitive)
  productNameLike=<PATTERN> Match by partial product name (case-insensitive)
  serialNumber=<SN>   Match by serial number (case-sensitive)
  devicePath=<PATH>   Match by partial device path (case-insensitive)
"""
private let notificationHelp = "Accepted for compatibility (errors are printed to stderr)"
#else
private let toolAbstract = "macOS CLI tool for switching monitor input sources via DDC/CI"
private let displaySpecifierHelp = """
  uuid=<UUID>         Match by UUID (case-insensitive, hyphens optional)
  productName=<NAME>  Match by exact product name (case-sensitive)
  productNameLike=<PATTERN> Match by partial product name (case-insensitive)
  serialNumber=<SN>   Match by serial number (case-sensitive)
"""
private let notificationHelp = "Send errors to Notification Center"
#endif

@main
struct Dispsel: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "dispsel",
        abstract: toolAbstract,
        discussion: """
        DISPLAY SPECIFIERS:
        \(displaySpecifierHelp)

          Multiple criteria can be joined with ':' (AND condition)
          Example: -d 'productNameLike=U4025QW:serialNumber=99XX99'

        INPUT SOURCES:
          Keywords (case-insensitive):
            dp, displayport, dp1, displayport1  (0x0f)
            dp2, displayport2                   (0x10)
            hdmi, hdmi1                         (0x11)
            hdmi2                               (0x12)
            usb, thunderbolt, usb1, thunderbolt1 (0x19)
            usb2, thunderbolt2                  (0x1B)

          Hex format: 0x0f, 0x11, etc.
          Decimal format: 15, 17, etc.
        """,
        version: "0.2.0",
        subcommands: [
            HelpCmd.self,
            ListCmd.self,
            SwitchCmd.self,
            KVMCmd.self,
            VolumeCmd.self,
        ],
        defaultSubcommand: HelpCmd.self,
    )
}

// MARK: - Global Options Group

struct GlobalOptionsGroup: ParsableArguments {
    @Flag(name: .shortAndLong, help: "Quiet mode (suppress all output)")
    var quiet: Bool = false

    @Flag(name: [.customShort("m"), .long], help: ArgumentHelp(stringLiteral: notificationHelp))
    var notification: Bool = false

    @Option(name: [.short, .long], help: "Display specifier")
    var display: String?

    /// Run a command with the global options, reporting errors through the output formatter
    ///
    /// The display specifier is parsed and checked for the current platform here,
    /// before the command queries any display.
    func run(_ command: Command) throws {
        // The formatter depends only on the quiet and notification flags,
        // so it is available for reporting display specifier errors as well.
        let formatter = OutputFormatter(
            options: GlobalOptions(quiet: quiet, notification: notification, displaySpecifier: nil),
        )

        do {
            var displaySpecifier: DisplaySpecifier?
            if let display {
                let specifier = try DisplaySpecifier.parse(display)
                try specifier.validate()
                displaySpecifier = specifier
            }

            let options = GlobalOptions(
                quiet: quiet,
                notification: notification,
                displaySpecifier: displaySpecifier,
            )
            try command.execute(options: options, formatter: formatter)
        } catch {
            formatter.printError(error.localizedDescription)
            throw ExitCode.failure
        }
    }
}

// MARK: - Help Command

struct HelpCmd: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "help",
        abstract: "Display help information",
    )

    @Argument(help: "The subcommand to show help for")
    var subcommand: String?

    func run() throws {
        if let subcommand {
            // Show help for specific subcommand
            switch subcommand.lowercased() {
            case "list":
                print(ListCmd.helpMessage())
            case "switch":
                print(SwitchCmd.helpMessage())
            case "kvm":
                print(KVMCmd.helpMessage())
            case "volume":
                print(VolumeCmd.helpMessage())
            default:
                throw ValidationError("Unknown subcommand '\(subcommand)'")
            }
        } else {
            // Show general help
            print(Dispsel.helpMessage())
        }
    }
}

// MARK: - List Command

struct ListCmd: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "list",
        abstract: "List all connected displays",
    )

    @OptionGroup var options: GlobalOptionsGroup

    func run() throws {
        try options.run(ListCommand())
    }
}

// MARK: - Switch Command

struct SwitchCmd: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "switch",
        abstract: "Switch input source",
        discussion: """
        USAGE:
          dispsel switch <INPUT_SOURCE>
          dispsel switch next <INPUT_SOURCE_LIST>

        Switch to a specific input source, or cycle to the next input from a list.
        """,
    )

    @Argument(parsing: .remaining, help: "Input source or 'next' followed by comma-separated list")
    var args: [String] = []

    @OptionGroup var options: GlobalOptionsGroup

    func run() throws {
        guard !args.isEmpty else {
            throw ValidationError("Missing expected argument '<input-source>'")
        }

        // Check if first argument is "next"
        if args[0].lowercased() == "next" {
            // Handle "switch next <list>" syntax
            guard args.count >= 2 else {
                throw ValidationError("Missing expected argument '<input-source-list>' after 'next'")
            }

            try options.run(SwitchNextCommand(inputSourceList: args[1]))
        } else {
            // Handle "switch <source>" syntax
            guard args.count == 1 else {
                throw ValidationError("Expected single argument, but got \(args.count)")
            }

            try options.run(SwitchCommand(inputSourceSpec: args[0]))
        }
    }
}

// MARK: - KVM Command

struct KVMCmd: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "kvm",
        abstract: "KVM control",
        subcommands: [Next.self],
    )

    struct Next: ParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "next",
            abstract: "Switch KVM to next input",
        )

        @OptionGroup var options: GlobalOptionsGroup

        func run() throws {
            try options.run(KVMNextCommand())
        }
    }
}

// MARK: - Volume Command

struct VolumeCmd: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "volume",
        abstract: "Set display volume",
        discussion: """
        USAGE:
          dispsel volume <VALUE>

        Set the display's speaker volume to the specified value.
        VALUE must be a decimal number between 0 and the display's maximum (typically 100).
        """,
    )

    @Argument(help: "Volume level (0 to display maximum, typically 100)")
    var value: Int

    @OptionGroup var options: GlobalOptionsGroup

    func run() throws {
        try options.run(VolumeCommand(volumeValue: value))
    }
}
