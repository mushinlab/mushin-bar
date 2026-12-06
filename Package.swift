// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Searchbar",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "SearchbarCore"),
        .executableTarget(name: "Searchbar", dependencies: ["SearchbarCore"]),
        .testTarget(name: "SearchbarCoreTests", dependencies: ["SearchbarCore"]),
    ]
)
