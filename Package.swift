// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MushinBar",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "MushinBarCore"),
        .executableTarget(name: "MushinBar", dependencies: ["MushinBarCore"]),
        .testTarget(name: "MushinBarCoreTests", dependencies: ["MushinBarCore"]),
    ]
)
