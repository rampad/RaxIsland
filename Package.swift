// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "RaxIsland",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "RaxIsland",
            path: "Sources/RaxIsland",
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        .testTarget(
            name: "RaxIslandTests",
            dependencies: ["RaxIsland"],
            path: "Tests/RaxIslandTests"
        )
    ],
    swiftLanguageVersions: [.v5]
)
