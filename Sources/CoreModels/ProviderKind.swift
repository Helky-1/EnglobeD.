import Foundation

/// The media backends Englobed can talk to.
///
/// IPTV and Stremio are functional; Twitch remains reserved for future work.
/// Features above the provider layer use ``MediaProvider`` and its capability
/// contracts; a provider kind does not imply support for every media feature.
public enum ProviderKind: String, Codable, Sendable, CaseIterable {
    case iptv
    case stremio
    /// TODO(Englobed): Twitch live integration — no implementation yet.
    case twitch

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case Self.iptv.rawValue: self = .iptv
        case Self.stremio.rawValue: self = .stremio
        case Self.twitch.rawValue: self = .twitch
        default:
            // Retired Plozz provider kinds are not readable in Englobed builds.
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported provider kind '\(raw)' in Englobed"
            )
        }
    }

    /// Provider kinds that have a registered factory and sign-in flow today.
    public static let functionalCases: [ProviderKind] = [.iptv, .stremio]

    public var isFunctional: Bool { Self.functionalCases.contains(self) }

    public var displayName: String {
        switch self {
        case .iptv: return "IPTV"
        case .stremio: return "Stremio"
        case .twitch: return "Twitch"
        }
    }

    public var metadataRichnessRank: Int {
        switch self {
        case .stremio: return 1
        case .iptv, .twitch: return 0
        }
    }

    public var usesMediaBrowserAPI: Bool { false }

    public var supportsAccountReauthentication: Bool {
        switch self {
        case .stremio: true
        case .iptv, .twitch: false
        }
    }

    public var permitsCredentialTransfer: Bool { true }

    public var playbackInfoIsIdempotent: Bool {
        switch self {
        case .stremio: return true
        case .iptv, .twitch: return false
        }
    }

    /// Former managed-server / share / music-only kinds — always false in Englobed.
    public var isRetiredManagedMediaKind: Bool { false }

    public var isMusicOnlyProvider: Bool { false }
}