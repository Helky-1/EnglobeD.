import Foundation

/// How Englobed can treat a stream for playback vs display.
public enum StreamPlayability: String, Sendable, Equatable, Hashable {
    case directHTTP
    case torrent
    case youtube
    case external
    case unsupported

    /// Only direct HTTP(S) streams are currently playable in-app.
    public var isPlayable: Bool { self == .directHTTP }
}

extension StreamPlayability {
    /// Priority: url http(s) > infoHash > ytId > externalUrl.
    public static func classify(_ stream: Stream) -> StreamPlayability {
        if let url = stream.url?.trimmingCharacters(in: .whitespacesAndNewlines), !url.isEmpty,
           let parsed = URL(string: url),
           let scheme = parsed.scheme?.lowercased(),
           scheme == "http" || scheme == "https"
        {
            return .directHTTP
        }
        if let infoHash = stream.infoHash, !infoHash.isEmpty {
            return .torrent
        }
        if let ytId = stream.ytId, !ytId.isEmpty {
            return .youtube
        }
        if let external = stream.externalUrl, !external.isEmpty, stream.url == nil {
            return .external
        }
        return .unsupported
    }
}

/// Compatibility alias for earlier Englobed callers.
public typealias PlayabilityClass = StreamPlayability

extension Stream {
    public var playabilityClass: StreamPlayability {
        StreamPlayability.classify(self)
    }

    public var playerRequestHeaders: [String: String] {
        behaviorHints.proxyHeaders?.request ?? [:]
    }
}
