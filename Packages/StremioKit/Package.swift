// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "StremioKit",
    // Match Config/version.xcconfig → TVOS_DEPLOYMENT_TARGET.
    platforms: [
        .tvOS(.v26),
        .macOS(.v14),
    ],
    products: [
        .library(name: "StremioKit", targets: ["StremioKit"]),
    ],
    targets: [
        .target(
            name: "StremioKit",
            dependencies: [],
            swiftSettings: [
                .unsafeFlags(["-strict-concurrency=complete"]),
            ]
        ),
        .testTarget(
            name: "StremioKitTests",
            dependencies: ["StremioKit"],
            resources: [
                .copy("Fixtures"),
            ],
            swiftSettings: [
                .unsafeFlags(["-strict-concurrency=complete"]),
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
