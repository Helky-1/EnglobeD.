// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "StremioKit",
    platforms: [
        .tvOS(.v18),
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
