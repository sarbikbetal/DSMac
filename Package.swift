// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DSMac",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(name: "DS4Core", targets: ["DS4Core"]),
        .library(name: "InputMapper", targets: ["InputMapper"]),
        .executable(name: "DSMac", targets: ["DSMac"]),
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
            name: "DSMac",
            dependencies: ["DS4Core", "InputMapper"],
            linkerSettings: [
                // Stamp modern SDK version into LC_BUILD_VERSION while keeping minos = 13.0
                // so macOS 26/27 enables native Liquid Glass sidebars & toolbars.
                .unsafeFlags(["-Xlinker", "-platform_version", "-Xlinker", "macos", "-Xlinker", "13.0", "-Xlinker", "26.0"]),
            ]
        ),
        .testTarget(
            name: "DS4Tests",
            dependencies: ["DS4Core", "InputMapper"]
        ),
    ]
)
