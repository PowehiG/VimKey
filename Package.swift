// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "VimKey",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "VimKeyCore", targets: ["VimKeyCore"]),
        .executable(name: "VimKey", targets: ["VimKeyApp"])
    ],
    targets: [
        .target(
            name: "VimKeyCore",
            path: "Sources/VimKeyCore"
        ),
        .executableTarget(
            name: "VimKeyApp",
            dependencies: ["VimKeyCore"],
            path: "Sources/VimKeyApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "VimKeyCoreTests",
            dependencies: ["VimKeyCore"],
            path: "Tests/VimKeyCoreTests"
        )
    ]
)
