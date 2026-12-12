// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "DiscMenuPlayer",
    platforms: [.tvOS(.v26)],
    products: [.library(name: "DiscMenuPlayer", type: .dynamic, targets: ["DiscMenuPlayer"])],
    dependencies: [
        // Lab tool only — prefer the app's local traits wrapper when possible.
        // Path relative to this package: ../../.. → repo Packages/
        .package(path: "../../../Packages/AetherEngineFeatures"),
    ],
    targets: [
        .target(name: "DiscMenuPlayer", dependencies: [
            .product(name: "AetherEngineFeatures", package: "AetherEngineFeatures"),
        ]),
    ],
    swiftLanguageModes: [.v5]
)
