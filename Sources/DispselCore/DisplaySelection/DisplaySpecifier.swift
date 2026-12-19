import Foundation

/// Represents criteria for selecting a display
public struct DisplaySpecifier: Sendable {
    /// Types of criteria for matching displays
    enum Criterion: Sendable {
        /// UUID match (case-insensitive, hyphens optional)
        case uuid(String)
        /// Product name exact match (case-sensitive)
        case productName(String)
        /// Product name partial match (case-insensitive)
        case productNameLike(String)
        /// Serial number exact match (case-sensitive)
        case serialNumber(String)
        /// Device path partial match (case-insensitive); Windows only
        case devicePath(String)

        /// Field name used in the specifier syntax
        var fieldName: String {
            switch self {
            case .uuid: "uuid"
            case .productName: "productName"
            case .productNameLike: "productNameLike"
            case .serialNumber: "serialNumber"
            case .devicePath: "devicePath"
            }
        }

        /// Value given for the field
        var value: String {
            switch self {
            case let .uuid(v), let .productName(v), let .productNameLike(v),
                 let .serialNumber(v), let .devicePath(v):
                v
            }
        }

        /// Whether the criterion can be used on the given platform
        func isSupported(on platform: Platform) -> Bool {
            switch (self, platform) {
            case (.uuid, .windows), (.devicePath, .macOS):
                false
            default:
                true
            }
        }
    }

    /// List of criteria (combined with AND logic)
    let criteria: [Criterion]

    /// Parse a display specifier from command-line string
    ///
    /// Syntax examples:
    /// - `uuid=ABC123`
    /// - `productNameLike=U4025QW:serialNumber=99XX99`
    /// - `ABC123` (no field name defaults to UUID)
    ///
    /// - Parameter input: Specifier string
    /// - Throws: DispselError.invalidDisplaySpecifier if parsing fails
    /// - Returns: DisplaySpecifier with parsed criteria
    public static func parse(_ input: String) throws -> DisplaySpecifier {
        let parts = input.split(separator: ":").map(String.init)
        var criteria: [Criterion] = []

        for part in parts {
            if part.contains("=") {
                let components = part.split(separator: "=", maxSplits: 1).map(String.init)
                guard components.count == 2 else {
                    throw DispselError.invalidDisplaySpecifier(specifier: input)
                }

                let key = components[0].trimmingCharacters(in: .whitespaces)
                let value = components[1].trimmingCharacters(in: .whitespaces)

                switch key {
                case "uuid":
                    criteria.append(.uuid(value))
                case "productName":
                    criteria.append(.productName(value))
                case "productNameLike":
                    criteria.append(.productNameLike(value))
                case "serialNumber":
                    criteria.append(.serialNumber(value))
                case "devicePath":
                    criteria.append(.devicePath(value))
                default:
                    throw DispselError.invalidDisplaySpecifier(specifier: input)
                }
            } else {
                // No field name = UUID
                criteria.append(.uuid(part.trimmingCharacters(in: .whitespaces)))
            }
        }

        guard !criteria.isEmpty else {
            throw DispselError.invalidDisplaySpecifier(specifier: input)
        }

        return DisplaySpecifier(criteria: criteria)
    }

    /// Check that every criterion is supported on the platform
    ///
    /// Called before any display is queried, so the user gets a clear message
    /// instead of "no matching display".
    ///
    /// - Parameter platform: Platform to check against (defaults to the current one)
    /// - Throws: DispselError.unsupportedSpecifier for the first unsupported criterion
    public func validate(for platform: Platform = .current) throws {
        if let unsupported = criteria.first(where: { !$0.isSupported(on: platform) }) {
            throw DispselError.unsupportedSpecifier(field: unsupported.fieldName)
        }
    }
}

/// Platforms dispsel runs on
public enum Platform: Sendable {
    case macOS
    case windows

    /// The platform dispsel was built for
    public static var current: Platform {
        #if os(Windows)
        .windows
        #else
        .macOS
        #endif
    }
}
