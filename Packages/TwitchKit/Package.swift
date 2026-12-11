// swift-tools-version: 6.1
import PackageDescription

/// Twitch Helix + Device Flow + HLS proxies / Usher + IRC chat (tvOS).
/// Foundation + CryptoKit + Security only — no external SPM dependencies.
let package = Package(
    name: "TwitchKit",
    platforms: [
        .tvOS(.v18),
        .macOS(.v14),
    ],
    products: [
        .library(name: "TwitchKit", targets: ["TwitchKit"]),
    ],
    targets: [
        .target(
            name: "TwitchKit",
            dependencies: [],
            swiftSettings: [
                .unsafeFlags(["-strict-concurrency=complete"]),
            ]
        ),
        .testTarget(
            name: "TwitchKitTests",
            dependencies: ["TwitchKit"],
            swiftSettings: [
                .unsafeFlags(["-strict-concurrency=complete"]),
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
