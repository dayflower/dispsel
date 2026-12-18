// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "dispsel",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "dispsel", targets: ["dispsel"])
    ],
    dependencies: [
        .package(url: "https://github.com/waydabber/AppleSiliconDDC.git", branch: "main"),
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.7.0")
    ],
    targets: [
        .executableTarget(
            name: "dispsel",
            dependencies: [
                "DispselCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser")
            ]
        ),
        .target(
            name: "DispselCore",
            dependencies: [
                .product(
                    name: "AppleSiliconDDC",
                    package: "AppleSiliconDDC",
                    condition: .when(platforms: [.macOS])
                ),
                .target(name: "CWinDisplay", condition: .when(platforms: [.windows]))
            ],
            linkerSettings: [
                .linkedLibrary("dxva2", .when(platforms: [.windows])),
                .linkedLibrary("setupapi", .when(platforms: [.windows])),
                .linkedLibrary("user32", .when(platforms: [.windows])),
                .linkedLibrary("advapi32", .when(platforms: [.windows]))
            ]
        ),
        .target(name: "CWinDisplay"),
        .testTarget(
            name: "DispselCoreTests",
            // swift-testing is bundled with Swift 6 toolchains (macOS and Windows).
            // It is not declared as a package dependency: building it from source on
            // Windows fails when the MSVC STL requires a newer Clang than the toolchain's.
            dependencies: ["DispselCore"]
        )
    ]
)
