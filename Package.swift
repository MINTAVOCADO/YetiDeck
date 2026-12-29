// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "YetiDeck",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "YetiDeck", targets: ["YetiDeck"])
    ],
    targets: [
        .executableTarget(
            name: "YetiDeck",
            path: "Sources/YetiDeck",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("IOKit"),
                .linkedFramework("Accelerate")
            ]
        )
    ]
)
