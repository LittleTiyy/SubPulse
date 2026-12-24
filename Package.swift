// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SubPulse",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "SubPulseCore", targets: ["SubPulseCore"]),
        .executable(name: "SubPulse", targets: ["SubPulseApp"]),
    ],
    targets: [
        .target(name: "SubPulseCore"),
        .executableTarget(name: "SubPulseApp", dependencies: ["SubPulseCore"]),
        .testTarget(name: "SubPulseCoreTests", dependencies: ["SubPulseCore"]),
    ]
)
