// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ds4-darwin",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(name: "DS4Core", targets: ["DS4Core"]),
        .library(name: "InputMapper", targets: ["InputMapper"]),
        .executable(name: "ds4-cli", targets: ["ds4-cli"]),
        .executable(name: "DS4Bar", targets: ["DS4Bar"]),
    ],
    targets: [
        .target(
            name: "DS4Core",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation"),
            ]
        ),
        .target(
            name: "InputMapper",
            dependencies: ["DS4Core"],
            linkerSettings: [
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("IOKit"),
                .linkedFramework("CoreFoundation"),
            ]
        ),
        .executableTarget(
            name: "ds4-cli",
            dependencies: ["DS4Core", "InputMapper"]
        ),
        .executableTarget(
            name: "DS4Bar",
            dependencies: ["DS4Core", "InputMapper"]
        ),
        .testTarget(
            name: "DS4Tests",
            dependencies: ["DS4Core", "InputMapper"]
        ),
    ]
)
