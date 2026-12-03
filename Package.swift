// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Monitors",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "Monitors", targets: ["Monitors"])
    ],
    targets: [
        .executableTarget(
            name: "Monitors",
            path: "Sources/Monitors",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("IOKit"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("CoreImage"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("CoreVideo"),
                .linkedFramework("Metal"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("ColorSync"),
                .linkedFramework("Carbon"),
                .linkedFramework("AppIntents"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
