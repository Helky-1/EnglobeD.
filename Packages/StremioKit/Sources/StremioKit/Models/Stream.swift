import Foundation

public struct StreamProxyHeaders: Codable, Sendable, Equatable, Hashable {
    public var request: [String: String]?
    public var response: [String: String]?

    public init(request: [String: String]? = nil, response: [String: String]? = nil) {
        self.request = request
        self.response = response
    }
}

public struct StreamBehaviorHints: Codable, Sendable, Equatable, Hashable {
    public var notWebReady: Bool?
    public var bingeGroup: String?
    public var videoSize: Int64?
    public var filename: String?
    public var videoHash: String?
    public var countryWhitelist: [String]?
    public var proxyHeaders: StreamProxyHeaders?

    public init(
        notWebReady: Bool? = nil,
        bingeGroup: String? = nil,
        videoSize: Int64? = nil,
        filename: String? = nil,
        videoHash: String? = nil,
        countryWhitelist: [String]? = nil,
        proxyHeaders: StreamProxyHeaders? = nil
    ) {
        self.notWebReady = notWebReady
        self.bingeGroup = bingeGroup
        self.videoSize = videoSize
        self.filename = filename
        self.videoHash = videoHash
        self.countryWhitelist = countryWhitelist
        self.proxyHeaders = proxyHeaders
    }

    private enum CodingKeys: String, CodingKey {
        case notWebReady, bingeGroup, videoSize, filename, videoHash
        case countryWhitelist, proxyHeaders
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        notWebReady = try container.decodeIfPresent(Bool.self, forKey: .notWebReady)
        bingeGroup = try container.decodeIfPresent(String.self, forKey: .bingeGroup)
        videoSize = container.decodeFlexibleInt64(forKey: .videoSize)
        filename = try container.decodeIfPresent(String.self, forKey: .filename)
        videoHash = try container.decodeIfPresent(String.self, forKey: .videoHash)
        countryWhitelist = try container.decodeIfPresent([String].self, forKey: .countryWhitelist)
        proxyHeaders = try container.decodeIfPresent(StreamProxyHeaders.self, forKey: .proxyHeaders)
    }
}

/// A playable (or display-only) stream offered by an addon.
public struct Stream: Codable, Sendable, Equatable, Hashable {
    public var url: String?
    public var ytId: String?
    public var infoHash: String?
    public var fileIdx: Int?
    public var externalUrl: String?
    public var name: String?
    public var title: String?
    public var description: String?
    public var subtitles: [SubtitleItem]
    public var sources: [String]?
    public var behaviorHints: StreamBehaviorHints

    /// Stable identity for UI lists (addon + primary locator + index).
    public var id: String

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
        sources: [String]? = nil,
        behaviorHints: StreamBehaviorHints = StreamBehaviorHints(),
        addonID: String = "",
        index: Int = 0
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
        self.sources = sources
        self.behaviorHints = behaviorHints
        self.id = Self.makeID(
            addonID: addonID,
            url: url,
            infoHash: infoHash,
            externalUrl: externalUrl,
            ytId: ytId,
            index: index
        )
    }

    private enum CodingKeys: String, CodingKey {
        case url, ytId, infoHash, fileIdx, externalUrl
        case name, title, description, subtitles, sources, behaviorHints
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        url = try container.decodeIfPresent(String.self, forKey: .url)
        ytId = try container.decodeIfPresent(String.self, forKey: .ytId)
        infoHash = try container.decodeIfPresent(String.self, forKey: .infoHash)
        fileIdx = container.decodeFlexibleInt(forKey: .fileIdx)
        externalUrl = try container.decodeIfPresent(String.self, forKey: .externalUrl)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        description = try container.decodeIfPresent(String.self, forKey: .description) ?? title
        subtitles = try container.decodeLossyElements(SubtitleItem.self, forKey: .subtitles)
        sources = try container.decodeIfPresent([String].self, forKey: .sources)
        behaviorHints = try container.decodeIfPresent(StreamBehaviorHints.self, forKey: .behaviorHints)
            ?? StreamBehaviorHints()
        id = Self.makeID(
            addonID: "",
            url: url,
            infoHash: infoHash,
            externalUrl: externalUrl,
            ytId: ytId,
            index: 0
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(url, forKey: .url)
        try container.encodeIfPresent(ytId, forKey: .ytId)
        try container.encodeIfPresent(infoHash, forKey: .infoHash)
        try container.encodeIfPresent(fileIdx, forKey: .fileIdx)
        try container.encodeIfPresent(externalUrl, forKey: .externalUrl)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(title, forKey: .title)
        try container.encodeIfPresent(description, forKey: .description)
        try container.encode(subtitles, forKey: .subtitles)
        try container.encodeIfPresent(sources, forKey: .sources)
        try container.encodeIfPresent(behaviorHints, forKey: .behaviorHints)
    }

    public func withStableID(addonID: String, index: Int) -> Stream {
        var copy = self
        copy.id = Self.makeID(
            addonID: addonID,
            url: url,
            infoHash: infoHash,
            externalUrl: externalUrl,
            ytId: ytId,
            index: index
        )
        return copy
    }

    public static func makeID(
        addonID: String,
        url: String?,
        infoHash: String?,
        externalUrl: String?,
        ytId: String?,
        index: Int
    ) -> String {
        let locator = url ?? infoHash ?? externalUrl ?? ytId ?? ""
        let raw = "\(addonID)|\(locator)|\(index)"
        return String(raw.hashValue)
    }
}

public struct StreamsResponse: Codable, Sendable, Equatable {
    public var streams: [Stream]
    public var skippedCount: Int

    public init(streams: [Stream] = [], skippedCount: Int = 0) {
        self.streams = streams
        self.skippedCount = skippedCount
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let lossy = try container.decodeLossyArray(Stream.self, forKey: .streams)
        streams = lossy.elements
        skippedCount = lossy.skippedCount
    }

    private enum CodingKeys: String, CodingKey {
        case streams
    }
}
