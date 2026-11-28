// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Isla",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Isla",
            path: "Sources/Isla",
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        .testTarget(
            name: "IslaTests",
            dependencies: ["Isla"],
            path: "Tests/IslaTests"
        )
    ],
    swiftLanguageVersions: [.v5]
)
