// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "SynoDownCore",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SynoCore",
            targets: ["SynoCore"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-testing.git", from: "0.10.0")
    ],
    targets: [
        .target(
            name: "SynoCore",
            path: "Sources/SynoCore"
        ),
        .testTarget(
            name: "SynoCoreTests",
            dependencies: [
                "SynoCore",
                .product(name: "Testing", package: "swift-testing")
            ],
            path: "Tests/SynoCoreTests"
        )
    ]
)
