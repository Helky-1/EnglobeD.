import Foundation

public struct MetaLink: Codable, Sendable, Equatable {
    public var name: String
    public var category: String
    public var url: String

    public init(name: String, category: String, url: String) {
        self.name = name
        self.category = category
        self.url = url
    }
}

public struct MetaVideo: Codable, Sendable, Equatable {
    public var id: String
    public var title: String?
    public var season: Int?
    public var episode: Int?
    public var released: String?
    public var thumbnail: String?
    public var overview: String?

    public init(
        id: String,
        title: String? = nil,
        season: Int? = nil,
        episode: Int? = nil,
        released: String? = nil,
        thumbnail: String? = nil,
        overview: String? = nil
    ) {
        self.id = id
        self.title = title
        self.season = season
        self.episode = episode
        self.released = released
        self.thumbnail = thumbnail
        self.overview = overview
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, name, season, episode, released, thumbnail, overview
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decodeIfPresent(String.self, forKey: .title)
            ?? container.decodeIfPresent(String.self, forKey: .name)
        season = try container.decodeIfPresent(Int.self, forKey: .season)
        episode = try container.decodeIfPresent(Int.self, forKey: .episode)
        if let string = try? container.decodeIfPresent(String.self, forKey: .released) {
            released = string
        } else if let number = try? container.decodeIfPresent(Double.self, forKey: .released) {
            released = String(number)
        } else {
            released = nil
        }
        thumbnail = try container.decodeIfPresent(String.self, forKey: .thumbnail)
        overview = try container.decodeIfPresent(String.self, forKey: .overview)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(title, forKey: .title)
        try container.encodeIfPresent(season, forKey: .season)
        try container.encodeIfPresent(episode, forKey: .episode)
        try container.encodeIfPresent(released, forKey: .released)
        try container.encodeIfPresent(thumbnail, forKey: .thumbnail)
        try container.encodeIfPresent(overview, forKey: .overview)
    }
}

/// Catalog / search preview metadata.
public struct MetaPreview: Codable, Sendable, Equatable {
    public var id: String
    public var type: String
    public var name: String
    public var poster: String?
    public var background: String?
    public var logo: String?
    public var releaseInfo: String?
    public var imdbRating: String?
    public var genres: [String]
    public var description: String?
    public var runtime: String?

    public init(
        id: String,
        type: String,
        name: String,
        poster: String? = nil,
        background: String? = nil,
        logo: String? = nil,
        releaseInfo: String? = nil,
        imdbRating: String? = nil,
        genres: [String] = [],
        description: String? = nil,
        runtime: String? = nil
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.poster = poster
        self.background = background
        self.logo = logo
        self.releaseInfo = releaseInfo
        self.imdbRating = imdbRating
        self.genres = genres
        self.description = description
        self.runtime = runtime
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, name, poster, background, logo, releaseInfo
        case imdbRating, genres, description, runtime
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        type = try container.decode(String.self, forKey: .type)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        poster = try container.decodeIfPresent(String.self, forKey: .poster)
        background = try container.decodeIfPresent(String.self, forKey: .background)
        logo = try container.decodeIfPresent(String.self, forKey: .logo)
        releaseInfo = Self.decodeFlexibleString(container, forKey: .releaseInfo)
        imdbRating = Self.decodeFlexibleString(container, forKey: .imdbRating)
        genres = try container.decodeIfPresent([String].self, forKey: .genres) ?? []
        description = try container.decodeIfPresent(String.self, forKey: .description)
        runtime = Self.decodeFlexibleString(container, forKey: .runtime)
    }

    private static func decodeFlexibleString(
        _ container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> String? {
        if let string = try? container.decodeIfPresent(String.self, forKey: key) {
            return string
        }
        if let number = try? container.decodeIfPresent(Double.self, forKey: key) {
            return String(number)
        }
        return nil
    }
}

/// Full metadata response for a title.
public struct MetaDetail: Codable, Sendable, Equatable {
    public var id: String
    public var type: String
    public var name: String
    public var poster: String?
    public var background: String?
    public var logo: String?
    public var releaseInfo: String?
    public var imdbRating: String?
    public var genres: [String]
    public var description: String?
    public var runtime: String?
    public var videos: [MetaVideo]
    public var cast: [String]
    public var director: [String]
    public var trailers: [Stream]
    public var links: [MetaLink]

    public init(
        id: String,
        type: String,
        name: String,
        poster: String? = nil,
        background: String? = nil,
        logo: String? = nil,
        releaseInfo: String? = nil,
        imdbRating: String? = nil,
        genres: [String] = [],
        description: String? = nil,
        runtime: String? = nil,
        videos: [MetaVideo] = [],
        cast: [String] = [],
        director: [String] = [],
        trailers: [Stream] = [],
        links: [MetaLink] = []
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.poster = poster
        self.background = background
        self.logo = logo
        self.releaseInfo = releaseInfo
        self.imdbRating = imdbRating
        self.genres = genres
        self.description = description
        self.runtime = runtime
        self.videos = videos
        self.cast = cast
        self.director = director
        self.trailers = trailers
        self.links = links
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, name, poster, background, logo, releaseInfo
        case imdbRating, genres, description, runtime, videos
        case cast, director, trailers, trailerStreams, links
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        type = try container.decode(String.self, forKey: .type)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        poster = try container.decodeIfPresent(String.self, forKey: .poster)
        background = try container.decodeIfPresent(String.self, forKey: .background)
        logo = try container.decodeIfPresent(String.self, forKey: .logo)
        releaseInfo = try container.decodeIfPresent(String.self, forKey: .releaseInfo)
        imdbRating = try container.decodeIfPresent(String.self, forKey: .imdbRating)
        genres = try container.decodeIfPresent([String].self, forKey: .genres) ?? []
        description = try container.decodeIfPresent(String.self, forKey: .description)
        runtime = try container.decodeIfPresent(String.self, forKey: .runtime)
        videos = try container.decodeLossyArray(MetaVideo.self, forKey: .videos)
        cast = try container.decodeIfPresent([String].self, forKey: .cast) ?? []
        if let directors = try? container.decodeIfPresent([String].self, forKey: .director) {
            director = directors
        } else if let one = try? container.decodeIfPresent(String.self, forKey: .director) {
            director = [one]
        } else {
            director = []
        }
        let trailerStreams = try container.decodeLossyArray(Stream.self, forKey: .trailerStreams)
        let legacyTrailers = try container.decodeLossyArray(Stream.self, forKey: .trailers)
        trailers = trailerStreams.isEmpty ? legacyTrailers : trailerStreams
        links = try container.decodeLossyArray(MetaLink.self, forKey: .links)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(type, forKey: .type)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(poster, forKey: .poster)
        try container.encodeIfPresent(background, forKey: .background)
        try container.encodeIfPresent(logo, forKey: .logo)
        try container.encodeIfPresent(releaseInfo, forKey: .releaseInfo)
        try container.encodeIfPresent(imdbRating, forKey: .imdbRating)
        try container.encode(genres, forKey: .genres)
        try container.encodeIfPresent(description, forKey: .description)
        try container.encodeIfPresent(runtime, forKey: .runtime)
        try container.encode(videos, forKey: .videos)
        try container.encode(cast, forKey: .cast)
        try container.encode(director, forKey: .director)
        try container.encode(trailers, forKey: .trailers)
        try container.encode(links, forKey: .links)
    }

    public var asPreview: MetaPreview {
        MetaPreview(
            id: id,
            type: type,
            name: name,
            poster: poster,
            background: background,
            logo: logo,
            releaseInfo: releaseInfo,
            imdbRating: imdbRating,
            genres: genres,
            description: description,
            runtime: runtime
        )
    }
}

public struct CatalogResponse: Codable, Sendable, Equatable {
    public var metas: [MetaPreview]

    public init(metas: [MetaPreview] = []) {
        self.metas = metas
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        metas = try container.decodeLossyArray(MetaPreview.self, forKey: .metas)
    }

    private enum CodingKeys: String, CodingKey {
        case metas
    }
}

public struct MetaResponse: Codable, Sendable, Equatable {
    public var meta: MetaDetail

    public init(meta: MetaDetail) {
        self.meta = meta
    }
}

public struct StreamsResponse: Codable, Sendable, Equatable {
    public var streams: [Stream]

    public init(streams: [Stream] = []) {
        self.streams = streams
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        streams = try container.decodeLossyArray(Stream.self, forKey: .streams)
    }

    private enum CodingKeys: String, CodingKey {
        case streams
    }
}

public struct SubtitlesResponse: Codable, Sendable, Equatable {
    public var subtitles: [SubtitleItem]

    public init(subtitles: [SubtitleItem] = []) {
        self.subtitles = subtitles
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        subtitles = try container.decodeLossyArray(SubtitleItem.self, forKey: .subtitles)
    }

    private enum CodingKeys: String, CodingKey {
        case subtitles
    }
}
