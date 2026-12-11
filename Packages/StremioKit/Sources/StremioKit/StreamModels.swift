import Foundation

public struct SubtitleItem: Codable, Sendable, Equatable {
    public var id: String?
    public var url: String
    public var lang: String?

    public init(id: String? = nil, url: String, lang: String? = nil) {
        self.id = id
        self.url = url
        self.lang = lang
    }
}

public struct StreamProxyHeaders: Codable, Sendable, Equatable {
    public var request: [String: String]
    public var response: [String: String]

    public init(request: [String: String] = [:], response: [String: String] = [:]) {
        self.request = request
        self.response = response
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        request = try container.decodeIfPresent([String: String].self, forKey: .request) ?? [:]
        response = try container.decodeIfPresent([String: String].self, forKey: .response) ?? [:]
    }

    private enum CodingKeys: String, CodingKey {
        case request, response
    }
}

public struct StreamBehaviorHints: Codable, Sendable, Equatable {
    public var notWebReady: Bool
    public var bingeGroup: String?
    public var videoSize: Int64?
    public var filename: String?
    public var videoHash: String?
    public var proxyHeaders: StreamProxyHeaders?

    public init(
        notWebReady: Bool = false,
        bingeGroup: String? = nil,
        videoSize: Int64? = nil,
        filename: String? = nil,
        videoHash: String? = nil,
        proxyHeaders: StreamProxyHeaders? = nil
    ) {
        self.notWebReady = notWebReady
        self.bingeGroup = bingeGroup
        self.videoSize = videoSize
        self.filename = filename
        self.videoHash = videoHash
        self.proxyHeaders = proxyHeaders
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        notWebReady = try container.decodeIfPresent(Bool.self, forKey: .notWebReady) ?? false
        bingeGroup = try container.decodeIfPresent(String.self, forKey: .bingeGroup)
        if let intValue = try? container.decodeIfPresent(Int64.self, forKey: .videoSize) {
            videoSize = intValue
        } else if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: .videoSize) {
            videoSize = Int64(doubleValue)
        } else {
            videoSize = nil
        }
        filename = try container.decodeIfPresent(String.self, forKey: .filename)
        videoHash = try container.decodeIfPresent(String.self, forKey: .videoHash)
        proxyHeaders = try container.decodeIfPresent(StreamProxyHeaders.self, forKey: .proxyHeaders)
    }

    private enum CodingKeys: String, CodingKey {
        case notWebReady, bingeGroup, videoSize, filename, videoHash, proxyHeaders
    }
}

/// A playable (or display-only) stream offered by an addon.
public struct Stream: Codable, Sendable, Equatable {
    public var url: String?
    public var ytId: String?
    public var infoHash: String?
    public var fileIdx: Int?
    public var externalUrl: String?
    public var name: String?
    public var title: String?
    public var description: String?
    public var subtitles: [SubtitleItem]
    public var behaviorHints: StreamBehaviorHints

    public init(
        url: String? = nil,
        ytId: String? = nil,
        infoHash: String? = nil,
        fileIdx: Int? = nil,
        externalUrl: String? = nil,
        name: String? = nil,
        title: String? = nil,
        description: String? = nil,
        subtitles: [SubtitleItem] = [],
        behaviorHints: StreamBehaviorHints = StreamBehaviorHints()
    ) {
        self.url = url
        self.ytId = ytId
        self.infoHash = infoHash
        self.fileIdx = fileIdx
        self.externalUrl = externalUrl
        self.name = name
        self.title = title
        self.description = description
        self.subtitles = subtitles
        self.behaviorHints = behaviorHints
    }

    private enum CodingKeys: String, CodingKey {
        case url, ytId, infoHash, fileIdx, externalUrl
        case name, title, description, subtitles, behaviorHints
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        url = try container.decodeIfPresent(String.self, forKey: .url)
        ytId = try container.decodeIfPresent(String.self, forKey: .ytId)
        infoHash = try container.decodeIfPresent(String.self, forKey: .infoHash)
        fileIdx = try container.decodeIfPresent(Int.self, forKey: .fileIdx)
        externalUrl = try container.decodeIfPresent(String.self, forKey: .externalUrl)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        description = try container.decodeIfPresent(String.self, forKey: .description)
            ?? title
        subtitles = try container.decodeLossyArray(SubtitleItem.self, forKey: .subtitles)
        behaviorHints = try container.decodeIfPresent(StreamBehaviorHints.self, forKey: .behaviorHints)
            ?? StreamBehaviorHints()
    }
}

/// How Englobed can treat a stream for playback vs display.
public enum PlayabilityClass: String, Sendable, Equatable {
    case directHTTP
    case torrent
    case youtube
    case external
    case unsupported

    /// Only direct HTTP(S) streams are currently playable in-app.
    public var isPlayable: Bool { self == .directHTTP }
}

extension Stream {
    public var playabilityClass: PlayabilityClass {
        if let url, let parsed = URL(string: url),
           let scheme = parsed.scheme?.lowercased(),
           scheme == "http" || scheme == "https"
        {
            return .directHTTP
        }
        if infoHash != nil { return .torrent }
        if ytId != nil { return .youtube }
        if externalUrl != nil { return .external }
        return .unsupported
    }

    /// Request headers the player should attach for proxied HTTP streams.
    public var playerRequestHeaders: [String: String] {
        behaviorHints.proxyHeaders?.request ?? [:]
    }
}
