// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DisplayUtility",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "DisplayUtility", targets: ["DisplayUtility"])
    ],
    targets: [
        .executableTarget(
            name: "DisplayUtility",
            path: "Sources/DisplayUtility",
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
