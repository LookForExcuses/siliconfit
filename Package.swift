// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SiliconFit",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "SiliconFitCore",
            targets: ["SiliconFitCore"]
        ),
        .executable(
            name: "siliconfit",
            targets: ["SiliconFitCLI"]
        ),
        .executable(
            name: "SiliconFitApp",
            targets: ["SiliconFitApp"]
        )
    ],
    targets: [
        .target(
            name: "SiliconFitCore",
            resources: [
                .process("Resources")
            ]
        ),
        .executableTarget(
            name: "SiliconFitCLI",
            dependencies: ["SiliconFitCore"]
        ),
        .executableTarget(
            name: "SiliconFitApp",
            dependencies: ["SiliconFitCore"]
        ),
        .testTarget(
            name: "SiliconFitTests",
            dependencies: ["SiliconFitCore"]
        )
    ]
)
