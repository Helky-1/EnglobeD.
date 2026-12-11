let package = Package(
    name: "Plozz",
    // Required before any target may own localized resources, and — more
    // importantly here — it is what makes the Swift compiler's string extraction
    // emit per-module tables for this package's targets. Without it,
    // `xcodebuild -exportLocalizations` silently produces an EMPTY catalog even
    // when `.stringsdata` files are being written. See docs/localization.md.
    defaultLocalization: "en",
    // Floor must match Config/version.xcconfig → TVOS_DEPLOYMENT_TARGET (26.0).
    platforms: [
        .tvOS(.v26)
    ],
    products: [
        .library(name: "CoreModels", targets: ["CoreModels"]),
        .library(name: "CoreNetworking", targets: ["CoreNetworking"]),
        .library(name: "CoreUI", targets: ["CoreUI"]),
        .library(name: "MetadataKit", targets: ["MetadataKit"]),
        .library(name: "FeatureDiscoveryCore", targets: ["FeatureDiscoveryCore"]),
        .library(name: "FeatureDiscovery", targets: ["FeatureDiscovery"]),

        .library(name: "ProviderIPTV", targets: ["ProviderIPTV"]),

        .library(name: "RatingsService", targets: ["RatingsService"]),
        .library(name: "CoreSecureStore", targets: ["CoreSecureStore"]),
        .library(name: "FeatureAuthCore", targets: ["FeatureAuthCore"]),
        .library(name: "FeatureAuth", targets: ["FeatureAuth"]),
        .library(name: "FeatureHomeCore", targets: ["FeatureHomeCore"]),
        .library(name: "FeatureHome", targets: ["FeatureHome"]),
        .library(name: "FeatureSearchCore", targets: ["FeatureSearchCore"]),
        .library(name: "FeaturePlayback", targets: ["FeaturePlayback"]),
        .library(name: "EnginePlozzigen", targets: ["EnginePlozzigen"]),
        .library(name: "FeatureSearch", targets: ["FeatureSearch"]),
        .library(name: "FeatureLiveTVCore", targets: ["FeatureLiveTVCore"]),
        .library(name: "FeatureLiveTV", targets: ["FeatureLiveTV"]),
        .library(name: "FeatureSettings", targets: ["FeatureSettings"]),
        .library(name: "FeatureProfiles", targets: ["FeatureProfiles"]),
        .library(name: "FeatureWatchlistCore", targets: ["FeatureWatchlistCore"]),
        .library(name: "TopShelfKit", targets: ["TopShelfKit"]),
        .library(name: "AppRuntime", targets: ["AppRuntime"]),
        .library(name: "AppShell", targets: ["AppShell"]),
        .library(name: "HeroUI", targets: ["HeroUI"]),
        .library(name: "OpenSubtitlesService", targets: ["OpenSubtitlesService"]),
        .library(name: "NavigationUpdateLink", targets: ["NavigationUpdateLink"]),
        .library(name: "ProviderStremio", targets: ["ProviderStremio"]),
        .library(name: "FeatureStremioCore", targets: ["FeatureStremioCore"]),
        .library(name: "FeatureStremio", targets: ["FeatureStremio"]),
        .library(name: "FeatureTwitchCore", targets: ["FeatureTwitchCore"]),
        .library(name: "FeatureTwitch", targets: ["FeatureTwitch"]),
    ],
    dependencies: [
        .package(path: "Packages/StremioKit"),
        .package(path: "Packages/TwitchKit"),
        // AetherEngine — production media player engine for Apple platforms.
        // FFmpeg demuxes, VideoToolbox decodes, AVPlayer handles Dolby Atmos.
        // Powers the native HLS-fMP4 remux path for MKV → DoVi + Atmos + seek.
        // See docs/playback-engines.md for integration and fork corrections.
        //
        // Pinned to the playback-corrected fork integrating upstream 7.66.0
        // (8e74bbb5cfde75287305c535c243c1ef9d96549c). This retains Plozz's
        // AAC timing, ASS duration, dynamic linkage, frame/cache APIs and privacy manifest,
        // plus bounded position-aware compressed-source preparation and older-runtime cleanup.
        //
        // Everything the old `plozz-pin-*` stack existed for is upstream
        // as of 5.23.2:
        //   - E-AC-3 JOC / Atmos detection probe            (#214, upstream 5.21.0+)
        //   - opt-in AVAudioSession release on teardown     (#215, upstream 5.23.0+)
        //   - slow-source VOD seek recovery, no clock revert (#216, upstream 5.23.1+)
        // each with upstream's own follow-up hardening on top (JOC scan correctness,
        // engine-level + off-main-actor session release, and three seek-loop edges).
        //
        // 5.23.5 also carries the fix for AetherEngine#222, which we reported: an
        // E-AC-3 title whose first segment contains no audio wedged the muxer at
        // 00:00, because the cut path forced a moov with no parsed frame to build
        // `dec3` from. Every Jellyfin direct-play of such a file fell back to a full
        // server transcode. The fix primes the muxer with a real audio frame, so the
        // E-AC-3 stream-copy (and its Atmos signaling) is preserved rather than
        // bridged away.
        //
        // 5.23.7 is the reason this bump is not optional: 5.23.4 (which 5.23.5
        // carries) anchored the reported buffer frontier at the consumer's fetch
        // target, and that anchor only holds inside an uninterrupted fetch
        // sequence. A seek removes the bound, so for one tick the walk measured a
        // freshly produced band against the position the seek jumped away from and
        // reported a lead the size of the seek distance (a field report saw ~35 min
        // claimed over a playhead with nothing resident ahead of it). 5.23.7 bounds
        // the anchor to the fetch sequence and falls back to the playhead outside
        // it. Never take 5.23.4 without 5.23.7.
        // Later fork-only corrections are retained below.
        //
        // Still pinned by exact SHA rather than a version range: the engine is the
        // playback path, so a bump is a deliberate, device-tested change.
        //
        // Now 6.0.2 (was 5.23.8). Two things about this bump are worth knowing
        // before anyone moves it again:
        //
        //   * Take 6.0.1 or later, never 6.0.0. LibDovi shipped its visionOS
        //     slices and a tvOS floor correction together as 1.1.0; a raised
        //     floor is breaking, so SwiftPM resolved that minor into every
        //     consumer pinning `from: "1.0.x"` and then failed on the mismatch
        //     instead of backing off. LibDovi 1.1.0 was withdrawn and republished
        //     as 2.0.0, which 6.0.1+ pins. 6.0.0 still points at the withdrawn
        //     tag and does not resolve at all.
        //   * 6.0.0 raised the engine's tvOS floor to 17.0 — a correction, since
        //     LibDovi's tvOS slices were always built `-mtvos-version-min=17.0`.
        //     Plozz targets tvOS 18, so this costs us nothing. It is the only
        //     breaking change across the 84 releases in this range; no public
        //     symbol was removed or renamed.
        //
        // The 6.34.1 update used its release commit rather than moving HEAD.
        // A `revision:` pin always names the immutable commit, not an annotated
        // tag object's id. The current release is identified above.
        //
        // Moved up from 6.15.2. Nineteen minors plus patches, every one documented
        // drop-in with no consumer source change and no symbol removed or renamed.
        // Three carry behaviour changes worth knowing before anyone moves this again:
        //   - 6.32.0 a BRIDGED source of two channels or fewer is now delivered as
        //     FLAC rather than E-AC-3. Bridging is the path taken only when a track
        //     can't be stream-copied, so Atmos/E-AC-3 direct play is untouched; what
        //     changes is the carriage of small bridged tracks. The #165 encoder
        //     cascade was re-derived from the codec id to match.
        //   - 6.33.0 a session against an origin that is REFUSING it now keeps
        //     retrying for up to 600s per refusal window (reporting
        //     `.stalled(reconnecting:)`) instead of failing at ~212s. Slow origins
        //     recover where they used to give up; a genuinely dead one takes longer
        //     to say so.
        //   - 6.16.0 the display-criteria settle gate finally receives mode-switch
        //     notifications — it had never received one. Plozz drives its HDR veil
        //     off that gate (`DisplaySettleObserver` → `hdrTransition`), so this is
        //     the one to watch on a real panel after a bump.
        // Also in range and directly useful to shapes Plozz serves: 6.21.0/6.22.x
        // (HLS-rendition and system-toggled subtitles), 6.23.1/6.25.3 (bitmap
        // subtitles after a seek), 6.25.x (black-screen classes on the loopback VOD
        // path, against UHD-BD remuxes), and 6.26.0 (`state = .error(...)` gains an
        // additive classification API).
        //
        // 6.13.0's `hasFirstFrameReadyForDisplay` is still unused here — Plozz
        // approximates it with `awaitingFirstFrame`. Still worth revisiting.
        //
        // Moved up from 6.56.9. This range is additive for Plozz's host API.
        // 6.57.0 moves Aether's private FFmpeg binaries to namespaced framework
        // names (FFmpegBuild 3.0.0); Plozz imports only AetherEngine, so no source
        // changes are required. Playback fixes include VFW/VC-1 picture ordering,
        // HLS audio-language publication, live-axis/rejoin placement, AC-4 probe
        // startup, and fixed-HDR panel detection. New reload, software-path,
        // audio-delivery, and lip-sync APIs remain opt-in.
        //
        // 7.1.1 raises the engine floor to iOS/tvOS 18 (already Plozz's minimum)
        // without removing public APIs. The 6.66.0 -> 7.1.1 range fixes source
        // reload transport/seek preservation, remounted playback surfaces,
        // software first-frame pause handling, and HDR/DoVi output classification.
        // FFmpegBuild advances to 3.3.x with matching archive dSYMs. New optional
        // transport and Dolby Vision policies retain their upstream defaults.
        //
        // 7.7.1 preserves HDR routing across audio changes and background reloads,
        // keeps the native Now Playing host across screensaver recovery, and
        // avoids dispatch-pool starvation in loopback I/O. FFmpegBuild 3.4.x adds
        // AV1 Dolby Vision sample-entry support; deployment targets are unchanged.
        //
        // 7.8.1 includes the merged item-diagnostic and subtitle-OCR fixes:
        // native log reads stay off the main actor, and Vision recognition stays
        // off Swift's cooperative executor with bounded, cancellation-safe admission.
        // It also fixes Matroska keyframe segment boundaries and bridged-audio
        // priming. FFmpegBuild advances to 3.4.x; platform minimums are unchanged.
        // The new live-recording API remains opt-in and is not enabled here.
        //
        // 7.10.0 publishes the structural HDR10+ validator and cancellable
        // whole-probe controls, including the follow-up fixes for retained
        // positive evidence, stream analysis, and HTTP origin-slot waiting.
        // Plozz retains its provider and HTTP transport safeguards.
        //
        // 7.15.1 notices a media services reset after tvOS sleep instead of
        // reloading onto the invalidated player, stops waiting on a media server
        // that no longer answers (AetherEngine#597), keeps the playhead through a
        // rebuild raised just after another (#464), and no longer latches an HDR
        // refusal made while the display is ineligible (#535). 7.11.0 matches
        // audio and subtitle language preferences on parsed tags (en-US answers
        // en), which can change the default track picked for some titles.
        // FFmpegBuild advances to 3.5.x (FFmpeg n8.1.3); platform minimums are
        // unchanged.
        //
        // 7.16.1 carries the two stage-2 recovery fixes Plozz contributed for
        // issue #61 (AetherEngine#621, #623): the media fallback comes back where
        // the refused item was placed instead of the session's first mount, and a
        // recovery reload leaves a paused viewer paused instead of starting the
        // title behind the tvOS screensaver. 7.16.0 keeps IPTV path credentials
        // out of the engine log; 7.15.2 times remote-HLS sourceTime to the picture.
        //
        // 7.22.2 waits for an observed display switch before offering an unproven
        // HDR master and never latches a refusal raised mid-switch (#667/#669).
        // FFmpegBuild advances to 3.6.x; see docs/playback-engines.md for the
        // intervening playback changes and HDR10+ verification limits.
        //
        // 7.23.0 prevents a pre-seek audio buffer from entering the flushed
        // output queue (DEC-106), which could leave a software seek silent until
        // the clock caught up. Its subtitle packet store also appends in place
        // instead of copying every retained packet on each addition (PERF-107).
        // The fork also corrects ASS/SSA subtitle decoding: packets with neither
        // a decoded end nor a source duration are not given a synthetic five-second
        // life.
        //
        // The current fork retains that correction and exports the engine dynamically.
        // Height-channel conversion and FEL reconstruction are disabled.
        // Progressive segment delivery remains off.
        // Both apps embed the engine framework and its dependency notices.
        //
        // AAC-LC MP4 tracks whose timestamps drift from their decoded sample
        // clock selectively use timestamp-aware resampling (#89). Ordinary AAC
        // and rounding-only jitter keep stream-copy; SMB and video timing do not change.
        //
        // SMB enters AetherEngine only through Plozz's protocol-neutral custom-source
        // bridge; the engine's legacy SMB URL product is not linked.
        // 7.48.0 adds VP9 hardware decoding where available, AV1 Dolby Vision,
        // software-path spatial audio, and bounded MPEG-DASH VOD support.
        // FFmpegBuild 3.15.0 is owned by the engine.
        // New host-controlled Now Playing and background retention remain opt-in.
        // 7.51.0 includes route-selected lossless PCM spatial beds from 7.50.0.
        // The fork retains Plozz's timing, subtitle, diagnostics and linkage fixes.
        // Shared SDR/HDR active-picture measurements include host-owned native players.
        // 7.53.1 corrects remote-HLS buffering, short forward seeks and tvOS MetalFX
        // availability. FFmpegBuild 3.11.1 adds AV1 forward-keyframe detection.
        // Audio shaping stays off; the host selects profile-scoped SDR upscaling.
        // Resume preroll backfill no longer opens a false native-scrub landing watch.
        // 7.66.0 includes AAC/PCE, subtitle-seek and packet-wait fixes.
        // FEL curve folding is available for beta on-demand playback; engine-owned Now Playing stays off.
        // Native media-selection IPC uses bounded off-main readers during media-service stalls.
        // Selective P7 conversion requires positive MEL/FEL evidence; unknown P7 keeps HDR10.
        // Buffered direct-rendering PCM supports audio-only sync correction without seeking.
        // 7.78.0 keeps Plozz's bounded native subtitle reads and gates MetalFX at tvOS 27.2.
        .package(
            url: "https://github.com/brandomoore/AetherEngine",
            revision: "83952cfc9c29a3ef4812a290e46f81526cb986bc",
            traits: ["DolbyVisionFelCurves"]
        ),
        // NOTE: FFmpegBuild (FFmpeg n8.1.x media libraries) and LibDovi (Dolby Vision
        // RPU parser) are transitive dependencies — AetherEngine declares and
        // consumes them. Object-audio conversion traits are intentionally disabled.
        // The retired hybrid-engine target needed
        // direct FFmpegBuild/LibDovi declarations; current Plozz targets do not
        // consume those products. AetherEngine owns their version alignment.
            ],
    targets: [
        // MARK: Core
        .target(
            name: "CoreModels",
            swiftSettings: [
                .define("PLOZZ_DIAGNOSTICS", .when(configuration: .debug))
            ]
        ),
        .target(
            name: "CoreNetworking",
            dependencies: ["CoreModels"]
        ),

        // MARK: Shared UI (design system + reusable tvOS components)
        .target(
            name: "CoreUI",
            dependencies: [
                "CoreModels", "MetadataKit",
                "NavigationUpdateLink"
            ],
            resources: [.process("Resources")]
        ),
        .target(name: "NavigationUpdateLink"),

        // MARK: Scalable external metadata/artwork (content-type-routed providers)
        //
        // Foundation-only so it stays unit-testable off-device. Houses the keyless,
        // per-IP artwork providers (AniList, Kitsu, TVmaze, Deezer, MusicBrainz),
        // the optional proxy/token-gated TMDb provider, the content-type classifier
        // + ArtworkRouter that picks the right provider chain, and a persistent
        // resolved-URL disk cache. This is the engine behind goals 1–5 scaling to
        // a large user base without a "bring your own API key" design.
        .target(
            name: "MetadataKit",
            dependencies: ["CoreModels", "CoreNetworking"]
        ),

        // MARK: Providers
                                .target(
            name: "ProviderIPTV",
            dependencies: ["CoreModels", "CoreNetworking"],
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        .target(
            name: "ProviderStremio",
            dependencies: [
                "CoreModels",
                "CoreNetworking",
                "CoreSecureStore",
                .product(name: "StremioKit", package: "StremioKit"),
            ]
        ),
        .target(
            name: "FeatureStremioCore",
            dependencies: [
                "CoreModels",
                "CoreNetworking",
                "CoreSecureStore",
                "ProviderStremio",
                .product(name: "StremioKit", package: "StremioKit"),
            ]
        ),
        .target(
            name: "FeatureStremio",
            dependencies: [
                "CoreModels",
                "CoreUI",
                "FeatureStremioCore",
                // Preview fixtures and LocalizedStringResource helpers surface
                // StremioKit model types (AddonDescriptor / link challenge).
                .product(name: "StremioKit", package: "StremioKit"),
            ]
        ),
        .target(
            name: "FeatureTwitchCore",
            dependencies: [
                "CoreModels",
                .product(name: "TwitchKit", package: "TwitchKit"),
            ]
        ),
        .target(
            name: "FeatureTwitch",
            dependencies: [
                "CoreModels",
                "CoreUI",
                "FeatureTwitchCore",
                "FeaturePlayback",
                .product(name: "TwitchKit", package: "TwitchKit"),
            ]
        ),
                .target(
            name: "RatingsService",
            dependencies: ["CoreModels", "CoreNetworking"]
        ),
        // MARK: Features
        .target(
            name: "FeatureDiscoveryCore",
            dependencies: ["CoreModels", "CoreNetworking"]
        ),
        .target(
            name: "FeatureDiscovery",
            dependencies: ["CoreModels", "CoreUI", "FeatureDiscoveryCore"]
        ),
        .target(
            name: "CoreSecureStore",
            dependencies: ["CoreModels"]
        ),
        .target(
            name: "FeatureAuthCore",
            dependencies: ["CoreModels", "CoreNetworking", "CoreSecureStore", "ProviderIPTV", "ProviderStremio"]
        ),
        .target(
            name: "FeatureAuth",
            dependencies: ["CoreModels", "CoreUI", "FeatureAuthCore", "FeatureStremio", "ProviderStremio"]
        ),
        .target(
            name: "FeatureHomeCore",
            dependencies: [
                "CoreModels",
                "CoreNetworking",
                // For `PersonDetailViewModel`, which lives here rather than in
                // FeatureHome so BOTH shells can build it: FeatureHome carries
                // unguarded tvOS-only API and is never compiled for iOS.
                "CoreUI",
                "MetadataKit",
                "RatingsService"
            ]
        ),
        .target(
            name: "HeroUI",
            dependencies: ["CoreModels", "CoreUI", "FeatureHomeCore", "MetadataKit"]
        ),
        .target(
            name: "FeatureHome",
            dependencies: ["CoreModels", "CoreNetworking", "CoreUI", "FeatureHomeCore", "HeroUI", "MetadataKit", "TopShelfKit", "RatingsService"]
        ),
        .target(
            name: "OpenSubtitlesService",
            dependencies: ["CoreModels", "CoreNetworking", "CoreSecureStore"]
        ),
        .target(
            name: "FeaturePlayback",
            dependencies: ["CoreModels", "CoreNetworking", "CoreUI", "MetadataKit", "OpenSubtitlesService"],
            resources: [.process("Resources")],
            linkerSettings: [
                // Force-link AVKit on tvOS so its `UIWindow (AVAdditions)`
                // category (which adds `avDisplayManager`, used to drive the
                // Dolby Vision / HDR display-mode switch) is registered at
                // runtime. Swift's autolink hint for a category-only reference
                // gets dropped through the SPM static-lib → app link, leaving the
                // selector unrecognized (instant crash) unless linked explicitly.
                .linkedFramework("AVKit", .when(platforms: [.tvOS]))
            ]
        ),
        .target(
            name: "FeatureSearchCore",
            dependencies: ["CoreModels", "CoreNetworking"]
        ),
        .target(
            name: "FeatureSearch",
            dependencies: ["CoreModels", "CoreUI", "FeatureSearchCore"]
        ),
        .target(
            name: "FeatureLiveTVCore",
            dependencies: ["CoreModels", "CoreNetworking"]
        ),
        .target(
            name: "FeatureLiveTV",
            dependencies: ["CoreModels", "CoreUI", "FeatureLiveTVCore"]
        ),
        .target(
            name: "FeatureSettings",
            dependencies: ["CoreModels", "CoreUI", "CoreNetworking", "FeatureProfiles", "OpenSubtitlesService",
                "FeatureStremio",
                "FeatureTwitch",
            ]
        ),
        .target(
            name: "FeatureProfiles",
            dependencies: ["CoreModels", "CoreUI"]
        ),
        .target(
            name: "FeatureWatchlistCore",
            dependencies: ["CoreModels"]
        ),

        // MARK: Sync & Setup (cross-device onboarding — feature-flagged, v1)
        //
        // Config and encrypted credential pairing, with secret-safe diagnostics.
                // Non-secret config auto-sync over CloudKit (CKSyncEngine, private DB).
        // Isolated here because it imports CloudKit; the pure snapshot<->records
        // core lives in CoreModels. Propagates the shared household setup
        // (descriptors, profiles, per-profile settings + membership) across one
        // Apple ID's devices. NEVER carries tokens/passwords (that's pairing).
                // MARK: Music (browse + audio playback engine)
        //
        // Self-contained music experience: aggregator/view models, the conditional
        // Music tab UI, and the app-scoped `AudioPlaybackController` (AVQueuePlayer
        // + background audio + Now Playing). Depends only on CoreModels/CoreUI so
        // it stays decoupled from the video feature modules.
                // MARK: Top Shelf (shared with the tvOS Top Shelf extension)
        //
        // `TopShelfSnapshot` + `TopShelfStore` have no package dependencies and are also
        // compiled directly into the Top Shelf extension by source path (see
        // project.yml). `TopShelfPublisher` imports CoreModels and is therefore
        // app-only — the extension never compiles it.
        .target(
            name: "TopShelfKit",
            dependencies: ["CoreModels"]
        ),

        // MARK: Crash reporting (opt-in, off by default)
        //

        // MARK: Protocol-neutral media transport
        // MARK: Offline downloads (headless, shared, platform-neutral)
        //
        // The offline-download FOUNDATION: a durable, resumable, transport-agnostic
        // download registry + queue + policy that both future iOS/iPadOS apps and
        // the tvOS app inherit. Depends only on CoreModels + the protocol-neutral
        // MediaTransportCore (the cursor byte API it downloads through). No UI /
        // Feature / provider modules — arch-guard keeps it a clean lower layer.
                // MARK: WebDAV/HTTP transport
        //
        // Foundation-only WebDAV/plain-HTTP adapter primitives built on the
        // protocol-neutral MediaTransportCore: origin/redirect discipline,
        // credential preflight + password/Bearer auth policy, exact-leaf TLS
        // pinning, per-(account, credential revision, origin, trust
        // revision, role) ephemeral session isolation, bounded PROPFIND
        // parsing, and validated ranged reads. See
        // `Sources/MediaTransportHTTP/README.md` for the adapter's scope.
        //
        // NOT consumed by AppShell/the App target — this is a standalone,
        // independently-testable module, not shipping app behavior yet.
        // Strict concurrency is opted into explicitly for this target only
        // (the package as a whole stays pinned to Swift 5 language mode; see
        // `swiftLanguageModes` below) so this new surface is held to a
        // stricter bar from day one.
        // MARK: SMB transport
        // MARK: WebDAV transport
        //
        // Composes the MediaTransportHTTP primitives (OPTIONS/PROPFIND/range
        // reads, origin/redirect/trust discipline) into a MediaTransportCore
        // adapter, mirroring MediaTransportSMB's shape. No SMBClient/URLSession
        // logic of its own — it only wires the HTTP primitives to the
        // protocol-neutral filesystem/byte-source contracts.
        // MARK: SFTP transport
        //
        // Layers a thin, read-only SFTP v3 subsystem client on top of Apple's
        // swift-nio-ssh (SSH transport only) and composes it into a
        // MediaTransportCore adapter, mirroring MediaTransportSMB's shape (a
        // stub-testable backend seam, cursor-safe random-access byte source). No
        // SSH/crypto logic of its own — swift-nio-ssh owns key exchange, ciphers,
        // and host-key verification; this module only frames the SFTP messages we
        // need and wires them to the protocol-neutral filesystem/byte-source
        // contracts.
        // MARK: NFS transport
        //
        // `TransportNFS` is a self-contained, dependency-free pure-Swift NFSv3
        // client (XDR + ONC-RPC + portmap + MOUNT + read-only NFSv3 procedures)
        // over NWConnection — the NFS analogue of `SMBClient`, but written
        // in-house because no shippable Swift NFS library exists (libnfs is LGPL,
        // a compliance risk for a closed-source App Store app). Foundation +
        // Network only; no CoreModels/MediaTransportCore dependency so the whole
        // protocol layer is unit-testable in isolation.
        // MARK: MediaTransportNFS adapter
        //
        // Composes the TransportNFS client into a MediaTransportCore adapter,
        // mirroring MediaTransportSMB/MediaTransportWebDAV exactly. The NFS
        // backend sits behind a protocol seam so the adapter/session/filesystem/
        // byte-source can be proven hermetically with a stubbed backend.
        // MARK: FTP/FTPS transport
        //
        // A minimal FTP protocol engine over Network.framework (NWConnection),
        // composed into the protocol-neutral MediaTransportCore adapter shape —
        // mirroring MediaTransportSMB/WebDAV. Supports plain FTP + implicit FTPS
        // (TLS from connect); explicit FTPS (AUTH TLS/StartTLS) is unavailable on
        // tvOS (Network.framework has no StartTLS) and is rejected at connect.
        // Random-access playback reads use REST (restart offset) + RETR.
        // libass is built from pinned upstream source to retain ARM NEON kernels.
        // Only font/text libraries are prebuilt; no second media engine is linked.
        .binaryTarget(
            name: "Libfreetype",
            url: "https://github.com/mpvkit/libass-build/releases/download/0.17.5/Libfreetype.xcframework.zip",
            checksum: "496ca62488530e14b1e4624d20ee2b237c0bd675cd70c19da578a5768302d02d"
        ),
        .binaryTarget(
            name: "Libfribidi",
            url: "https://github.com/mpvkit/libass-build/releases/download/0.17.5/Libfribidi.xcframework.zip",
            checksum: "bc15e097b892f2f90424e4a27ba287070cc2f98a74a4da10e6d2481d15cf5ff9"
        ),
        .binaryTarget(
            name: "Libharfbuzz",
            url: "https://github.com/mpvkit/libass-build/releases/download/0.17.5/Libharfbuzz.xcframework.zip",
            checksum: "aa8e0b9ca0387dac74e3e93c86e34d11982bb013b28022d0e6966a8427a35b2e"
        ),
        .binaryTarget(
            name: "Libunibreak",
            url: "https://github.com/mpvkit/libass-build/releases/download/0.17.5/Libunibreak.xcframework.zip",
            checksum: "940d9833cf4477d0a260d9f2b4066125bc0ff7bbc111ac3c90e774765b77a559"
        ),
        .target(
            name: "Libass",
            dependencies: ["Libfreetype", "Libfribidi", "Libharfbuzz", "Libunibreak"],
            path: "Vendor/Libass",
            exclude: [
                "COPYING", "UPSTREAM.json", "FreeType-LICENSE.txt", "HarfBuzz-LICENSE.txt",
                "FriBidi-LICENSE.txt", "libunibreak-LICENSE.txt"
            ],
            sources: [
                "asm", "libass/c", "PlozzASSBlend.c",
                "libass/ass.c", "libass/ass_arabic_charmap.c", "libass/ass_bitmap.c",
                "libass/ass_bitmap_engine.c", "libass/ass_blur.c", "libass/ass_cache.c",
                "libass/ass_coretext.c", "libass/ass_drawing.c", "libass/ass_filesystem.c",
                "libass/ass_font.c", "libass/ass_fontselect.c", "libass/ass_library.c",
                "libass/ass_outline.c", "libass/ass_parse.c", "libass/ass_rasterizer.c",
                "libass/ass_render.c", "libass/ass_render_api.c", "libass/ass_shaper.c",
                "libass/ass_string.c", "libass/ass_strtod.c", "libass/ass_utils.c"
            ],
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("."), .headerSearchPath("libass"),
                .headerSearchPath("dependency-headers/Libfreetype/freetype2"),
                .headerSearchPath("dependency-headers/Libfribidi/fribidi"),
                .headerSearchPath("dependency-headers/Libharfbuzz/harfbuzz"),
                .headerSearchPath("dependency-headers/Libunibreak"),
                .unsafeFlags(["-O3"])
            ],
            linkerSettings: [
                .linkedFramework("CoreText"), .linkedFramework("CoreGraphics"),
                .linkedLibrary("iconv"), .linkedLibrary("z"), .linkedLibrary("c++")
            ]
        ),

                        .define("PLOZZ_DISTRIBUTION_BUILD", .when(configuration: .release)),
                .define("HAVE_FT2", to: "1"),
                .headerSearchPath("jni"),
                .headerSearchPath("../Libass/dependency-headers/Libfreetype/freetype2"),
                .headerSearchPath("src/libbluray"), .headerSearchPath("contrib/libudfread/src")
            ] + discJavaSettings,
            linkerSettings: [.linkedFramework("CoreFoundation")]
        ),

        // MARK: AetherEngine integration (native HLS-fMP4 remux engine)
        //
        // Wraps AetherEngine (the upstream media-player library) behind Plozz's
        // `VideoEngine` protocol. AetherEngine handles: FFmpeg demux → on-device
        // copy-remux → localhost HLS-fMP4 → AVPlayer, with bounded segment cache,
        // backpressure, producer-restart seek, Dolby Vision signaling, and Atmos
        // passthrough. This module is the integration adapter — all Plozz-specific
        // orchestration (server progress, subtitles, routing) stays in
        // FeaturePlayback / PlayerViewModel.
                .target(
            name: "EnginePlozzigen",
            dependencies: [
                "CoreModels",
                "CoreNetworking",
                "MetadataKit",
                "FeaturePlayback",
                .product(name: "AetherEngine", package: "AetherEngine"),
                "Libass"
            ]
        ),

        .target(
            name: "AppRuntime",
            dependencies: [
                "CoreModels",
                "CoreNetworking",
                "CoreUI",
                "MetadataKit",
                "FeatureAuthCore",
                // The universal watchlist runtime lives here so tvOS and iOS share
                // one implementation instead of two 560-line copies.
                "FeatureHomeCore",
                "FeatureLiveTVCore",
                "FeaturePlayback",
                "FeatureWatchlistCore",
                "ProviderIPTV",
                "ProviderStremio",
                "FeatureStremio",
                "CoreSecureStore",
                "RatingsService",
            ]
        ),
        // MARK: App composition root
        .target(
            name: "AppShell",
            dependencies: [
                "AppRuntime",
                "CoreModels",
                "CoreNetworking",
                "CoreUI",
                "EnginePlozzigen",
                "FeatureDiscovery",
                "FeatureDiscoveryCore",
                "FeatureAuth",
                "FeatureStremio",
                "ProviderStremio",
                "FeatureHomeCore",
                "MetadataKit",
                "RatingsService",
                "FeatureHome",
                "FeatureLiveTV",
                "FeatureTwitch",
                "FeaturePlayback",
                "FeatureSearch",
                "FeatureSearchCore",
                "FeatureTwitchCore",
                "FeatureSettings",
                "FeatureProfiles",
                "FeatureWatchlistCore",
                "TopShelfKit"]
        ),
        
        // MARK: Test support (not a test target — shared doubles only)
        //
        // Test doubles that several suites need. SwiftPM cannot list one file in
        // two targets, so a shared double has to live in a target of its own;
        // otherwise it gets copy-pasted, which is exactly what happened here:
        // `RecordingHTTPClient` existed as four byte-identical copies (Trakt,
        // Simkl, AniList, MAL) and `StubURLProtocol` as two (HTTP, WebDAV), and
        // three of the four had already drifted to name the wrong service.
        // Consumers use `@testable import TestSupportNetworking`, so nothing here
        // needs to be `public`.
        .target(
            name: "TestSupportNetworking",
            dependencies: ["CoreModels", "CoreNetworking"],
            path: "Tests/TestSupportNetworking",
            swiftSettings: [.unsafeFlags(["-strict-concurrency=complete"])]
        ),
        .target(
            name: "TestSupportPerformance",
            path: "Tests/TestSupportPerformance"
        ),
        .target(
            name: "TestSupportContentRefresh",
            dependencies: ["FeatureHomeCore"],
            path: "Tests/TestSupportContentRefresh"
        ),

        // MARK: Tests (pure logic, no UI required)
        .testTarget(
            name: "CoreModelsTests",
            dependencies: ["CoreModels", "CoreUI", "TestSupportPerformance"]
        ),
                        .testTarget(
            name: "FeatureWatchlistCoreTests",
            dependencies: ["FeatureWatchlistCore", "CoreModels"]
        ),
                        .testTarget(
            name: "AppRuntimeTests",
            dependencies: [
                "AppRuntime", "CoreModels", "FeatureAuthCore", "FeatureHomeCore", "FeatureSearchCore",
                .target(name: "FeatureHome", condition: .when(platforms: [.tvOS])), "TestSupportPerformance", "TestSupportNetworking"
            ]
        ),
                .testTarget(
            name: "AppShellTests",
            dependencies: ["AppRuntime", "AppShell", "CoreModels", "FeatureHomeCore"]
        ),
        .testTarget(
            name: "CoreUITests",
            dependencies: ["CoreUI", "CoreModels", "TopShelfKit", "TestSupportPerformance"]
        ),
        .testTarget(
            name: "CoreNetworkingTests",
            dependencies: ["CoreNetworking", "CoreModels", "TestSupportNetworking"]
        ),
        .testTarget(
            name: "MetadataKitTests",
            dependencies: ["MetadataKit", "CoreModels", "TestSupportNetworking"]
        ),
        .testTarget(
            name: "FeatureDiscoveryTests",
            dependencies: ["FeatureDiscoveryCore", "CoreModels"]
        ),
                                .testTarget(
            name: "ProviderIPTVTests",
            dependencies: ["ProviderIPTV", "CoreModels", "CoreNetworking", "FeatureLiveTVCore", "TestSupportPerformance"]
        ),
                .testTarget(
            name: "RatingsServiceTests",
            dependencies: ["RatingsService", "CoreModels", "CoreNetworking"]
        ),
        .testTarget(
            name: "ProviderStremioTests",
            dependencies: [
                "ProviderStremio",
                "CoreModels",
                "CoreNetworking",
                "CoreSecureStore",
                .product(name: "StremioKit", package: "StremioKit"),
            ],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "FeatureStremioCoreTests",
            dependencies: [
                "FeatureStremioCore",
                "ProviderStremio",
                "CoreModels",
                "CoreNetworking",
                .product(name: "StremioKit", package: "StremioKit"),
            ]
        ),
        .testTarget(
            name: "FeatureTwitchCoreTests",
            dependencies: [
                "FeatureTwitchCore",
                "CoreModels",
                .product(name: "TwitchKit", package: "TwitchKit"),
            ]
        ),
        .testTarget(
            name: "FeatureAuthTests",
            dependencies: ["FeatureAuthCore", "CoreModels", "CoreNetworking"]
        ),
        .testTarget(
            name: "FeatureHomeTests",
            dependencies: [
                "FeatureHome",
                "FeatureHomeCore",
                "HeroUI",
                "CoreModels",
                "RatingsService",
                "TestSupportContentRefresh"
            ]
        ),
        .testTarget(
            name: "FeatureHomeCoreTests",
            dependencies: ["FeatureHomeCore", "CoreModels", "MetadataKit",
                           "CoreNetworking", "TestSupportPerformance", "TestSupportContentRefresh"]
        ),
        .testTarget(
            name: "FeatureSearchCoreTests",
            dependencies: ["FeatureSearchCore", "CoreModels"]
        ),
        .testTarget(
            name: "FeatureLiveTVCoreTests",
            dependencies: ["CoreModels", "FeatureLiveTVCore", "TestSupportPerformance"]
        ),
        .testTarget(
            name: "FeatureLiveTVTests",
            dependencies: ["FeatureLiveTV", "FeatureLiveTVCore"]
        ),
        .testTarget(
            name: "FeatureProfilesTests",
            dependencies: ["FeatureProfiles", "CoreModels"]
        ),
                .testTarget(
            name: "FeaturePlaybackTests",
            dependencies: ["FeaturePlayback", "CoreModels", "CoreUI", "CoreNetworking", "CoreSecureStore", "OpenSubtitlesService", "TestSupportPerformance", "TestSupportNetworking"]
        ),
        .testTarget(
            name: "ProviderPlaybackIntegrationTests",
            dependencies: ["AppRuntime", "FeaturePlayback", "FeatureAuthCore", "CoreNetworking", "CoreModels", "TestSupportNetworking"]
        ),
        .testTarget(
            name: "FeatureSettingsTests",
            dependencies: ["FeatureSettings", "CoreModels", "TestSupportNetworking"]
        ),
        .testTarget(
            name: "EnginePlozzigenTests",
            dependencies: [
                "CoreModels",
                "EnginePlozzigen",
                "TestSupportNetworking",
                "TestSupportPerformance",
                .product(name: "AetherEngine", package: "AetherEngine")],
            resources: [.copy("Fixtures"),
                        .copy("../SubtitlePresentationSupport/Fixtures/hevc-empty-sdtp-init.mp4"),
                        .copy("../SubtitlePresentationSupport/Fixtures/hevc-empty-sdtp-0.m4s")]
        )],
    // Pin Swift 5 language mode: the tools-version needed for `.tvOS(.v26)`
    // would otherwise default every module to Swift 6 language mode. The app
    // target (project.yml) still builds SWIFT_VERSION 5.9; keep SPM in lockstep.
    // Do not change SWIFT_STRICT_CONCURRENCY / language mode in phase 5.
    swiftLanguageModes: [.v5]
)
