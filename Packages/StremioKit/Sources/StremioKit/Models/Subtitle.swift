import Foundation

public struct SubtitleItem: Codable, Sendable, Equatable, Hashable {
    public var id: String
    public var url: String
    public var lang: String

    public init(id: String, url: String, lang: String) {
        self.id = id
        self.url = url
        self.lang = lang
    }

    private enum CodingKeys: String, CodingKey {
        case id, url, lang, language
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        url = try container.decode(String.self, forKey: .url)
        lang = try container.decodeIfPresent(String.self, forKey: .lang)
            ?? container.decodeIfPresent(String.self, forKey: .language)
            ?? ""
        if let explicit = try container.decodeIfPresent(String.self, forKey: .id) {
            id = explicit
        } else {
            id = "\(lang)|\(url)"
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(url, forKey: .url)
        try container.encode(lang, forKey: .lang)
    }
}

public struct SubtitlesResponse: Codable, Sendable, Equatable {
    public var subtitles: [SubtitleItem]
    public var skippedCount: Int

    public init(subtitles: [SubtitleItem] = [], skippedCount: Int = 0) {
        self.subtitles = subtitles
        self.skippedCount = skippedCount
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let lossy = try container.decodeLossyArray(SubtitleItem.self, forKey: .subtitles)
        subtitles = lossy.elements
        skippedCount = lossy.skippedCount
    }

    private enum CodingKeys: String, CodingKey {
        case subtitles
    }
}
