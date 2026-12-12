// swift-tools-version: 6.1

import PackageDescription

/// Local wrapper that pins upstream AetherEngine 7.82.0 with Englobed's
/// enabled traits. Host modules depend on product `AetherEngineFeatures`
/// (which re-exports `AetherEngine`) so trait selection stays in one place.
let package = Package(
    name: "AetherEngineFeatures",
    platforms: [
        .tvOS("17.4"),
    ],
    products: [
        .library(name: "AetherEngineFeatures", targets: ["AetherEngineFeatures"]),
    ],
    dependencies: [
        .package(
            url: "https://github.com/superuser404notfound/AetherEngine",
            exact: "7.82.0",
            traits: ["DolbyVisionFelCurves"]
        ),
    ],
    targets: [
        .target(
            name: "AetherEngineFeatures",
            dependencies: [
                .product(name: "AetherEngine", package: "AetherEngine"),
            ]
        ),
    ]
)
