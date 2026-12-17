// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WeightCore",
    defaultLocalization: "zh-Hans",
    platforms: [
        .iOS("26.0"),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "WeightCore",
            targets: ["WeightCore"]
        )
    ],
    targets: [
        .target(
            name: "WeightCore",
            path: "Sources/WeightCore"
        ),
        .testTarget(
            name: "WeightCoreTests",
            dependencies: ["WeightCore"],
            path: "Tests/WeightCoreTests"
        )
    ]
)
