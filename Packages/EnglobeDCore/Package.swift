// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "EnglobeDCore",
    platforms: [
        .tvOS(.v26),
        .macOS(.v14),
    ],
    products: [
        .library(name: "EnglobeDCore", targets: ["EnglobeDCore"]),
    ],
    targets: [
        .target(
            name: "EnglobeDCore",
            dependencies: []
        ),
        .testTarget(
            name: "EnglobeDCoreTests",
            dependencies: ["EnglobeDCore"]
        ),
    ],
    swiftLanguageModes: [.v5]
)
