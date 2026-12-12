// swift-tools-version: 6.2
import PackageDescription

/// Standalone entry for `swift test --package-path Packages/EnglobeDCore`.
/// Sources live in the monorepo under Sources/EnglobeDCore (symlinked here).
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
        .target(name: "EnglobeDCore"),
        .testTarget(
            name: "EnglobeDCoreTests",
            dependencies: ["EnglobeDCore"]
        ),
    ],
    swiftLanguageModes: [.v5]
)
