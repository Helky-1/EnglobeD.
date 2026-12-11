import Foundation

public struct MetaLink: Codable, Sendable, Equatable, Hashable {
    public var name: String?
    public var category: String?
    public var url: String?

    public init(name: String? = nil, category: String? = nil, url: String? = nil) {
        self.name = name
        self.category = category
        self.url = url
    }
}

public struct MetaTrailer: Codable, Sendable, Equatable, Hashable {
    public var source: String?
    public var type: String?

    public init(source: String? = nil, type: String? = nil) {
        self.source = source
        self.type = type
    }

    private enum CodingKeys: String, CodingKey {
        case source, type, ytId, name
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        source = try container.decodeIfPresent(String.self, forKey: .source)
            ?? container.decodeIfPresent(String.self, forKey: .ytId)
        type = try container.decodeIfPresent(String.self, forKey: .type)
            ?? container.decodeIfPresent(String.self, forKey: .name)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(source, forKey: .source)
        try container.encodeIfPresent(type, forKey: .type)
    }

    /// Compatibility with stream-shaped trailer fixtures.
    public var ytId: String? { source }
}

public struct MetaBehaviorHints: Codable, Sendable, Equatable, Hashable {
    public var defaultVideoId: String?
    public var hasScheduledVideos: Bool?

    public init(defaultVideoId: String? = nil, hasScheduledVideos: Bool? = nil) {
        self.defaultVideoId = defaultVideoId
        self.hasScheduledVideos = hasScheduledVideos
    }
}

public struct Video: Codable, Sendable, Equatable, Hashable {
    public var id: String
    public var title: String?
    public var season: Int?
    public var episode: Int?
    public var number: Int?
    public var released: Date?
    public var thumbnail: String?
    public var overview: String?
    public var streams: [Stream]?

    public init(
        id: String,
        title: String? = nil,
        season: Int? = nil,
        episode: Int? = nil,
        number: Int? = nil,
        released: Date? = nil,
        thumbnail: String? = nil,
        overview: String? = nil,
        streams: [Stream]? = nil
    ) {
        self.id = id
        self.title = title
        self.season = season
        self.episode = episode
        self.number = number
        self.released = released
        self.thumbnail = thumbnail
        self.overview = overview
        self.streams = streams
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, name, season, episode, number, released, thumbnail, overview, streams
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decodeIfPresent(String.self, forKey: .title)
            ?? container.decodeIfPresent(String.self, forKey: .name)
        season = container.decodeFlexibleInt(forKey: .season)
        episode = container.decodeFlexibleInt(forKey: .episode)
        number = container.decodeFlexibleInt(forKey: .number)
        released = StremioDates.decodeOptionalDate(from: container, forKey: .released)
        thumbnail = try container.decodeIfPresent(String.self, forKey: .thumbnail)
        overview = try container.decodeIfPresent(String.self, forKey: .overview)
        if container.contains(.streams), !(try container.decodeNil(forKey: .streams)) {
            streams = try container.decodeLossyElements(Stream.self, forKey: .streams)
        } else {
            streams = nil
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(title, forKey: .title)
        try container.encodeIfPresent(season, forKey: .season)
        try container.encodeIfPresent(episode, forKey: .episode)
        try container.encodeIfPresent(number, forKey: .number)
        try container.encodeIfPresent(released, forKey: .released)
        try container.encodeIfPresent(thumbnail, forKey: .thumbnail)
        try container.encodeIfPresent(overview, forKey: .overview)
        try container.encodeIfPresent(streams, forKey: .streams)
    }
}

/// Catalog / search preview metadata.
public struct MetaPreview: Codable, Sendable, Equatable, Hashable {
    public var id: String
    public var type: String
    public var name: String
    public var poster: String?
    public var posterShape: String?
    public var background: String?
    public var logo: String?
    public var description: String?
    public var releaseInfo: String?
    public var imdbRating: String?
    public var genres: [String]
    public var runtime: String?

    public init(
        id: String,
        type: String,
        name: String,
        poster: String? = nil,
        posterShape: String? = nil,
        background: String? = nil,
        logo: String? = nil,
        description: String? = nil,
        releaseInfo: String? = nil,
        imdbRating: String? = nil,
        genres: [String] = [],
        runtime: String? = nil
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.poster = poster
        self.posterShape = posterShape
        self.background = background
        self.logo = logo
        self.description = description
        self.releaseInfo = releaseInfo
        self.imdbRating = imdbRating
        self.genres = genres
        self.runtime = runtime
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, name, poster, posterShape, background, logo
        case description, releaseInfo, imdbRating, genres, runtime
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        type = try container.decode(String.self, forKey: .type)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        poster = try container.decodeIfPresent(String.self, forKey: .poster)
        posterShape = try container.decodeIfPresent(String.self, forKey: .posterShape)
        background = try container.decodeIfPresent(String.self, forKey: .background)
        logo = try container.decodeIfPresent(String.self, forKey: .logo)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        releaseInfo = Self.decodeFlexibleString(container, forKey: .releaseInfo)
        imdbRating = Self.decodeFlexibleString(container, forKey: .imdbRating)
        genres = try container.decodeIfPresent([String].self, forKey: .genres) ?? []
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
public struct MetaDetail: Codable, Sendable, Equatable, Hashable {
    public var id: String
    public var type: String
    public var name: String
    public var poster: String?
    public var posterShape: String?
    public var background: String?
    public var logo: String?
    public var description: String?
    public var releaseInfo: String?
    public var imdbRating: String?
    public var genres: [String]
    public var runtime: String?
    public var videos: [Video]
    public var videosSkipped: Int
    public var cast: [String]
    public var director: [String]
    public var writer: [String]?
    public var year: String?
    public var country: String?
    public var awards: String?
    public var website: String?
    public var trailers: [MetaTrailer]
    public var links: [MetaLink]
    public var behaviorHints: MetaBehaviorHints?

    public init(
        id: String,
        type: String,
        name: String,
        poster: String? = nil,
        posterShape: String? = nil,
        background: String? = nil,
        logo: String? = nil,
        description: String? = nil,
        releaseInfo: String? = nil,
        imdbRating: String? = nil,
        genres: [String] = [],
        runtime: String? = nil,
        videos: [Video] = [],
        videosSkipped: Int = 0,
        cast: [String] = [],
        director: [String] = [],
        writer: [String]? = nil,
        year: String? = nil,
        country: String? = nil,
        awards: String? = nil,
        website: String? = nil,
        trailers: [MetaTrailer] = [],
        links: [MetaLink] = [],
        behaviorHints: MetaBehaviorHints? = nil
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.poster = poster
        self.posterShape = posterShape
        self.background = background
        self.logo = logo
        self.description = description
        self.releaseInfo = releaseInfo
        self.imdbRating = imdbRating
        self.genres = genres
        self.runtime = runtime
        self.videos = videos
        self.videosSkipped = videosSkipped
        self.cast = cast
        self.director = director
        self.writer = writer
        self.year = year
        self.country = country
        self.awards = awards
        self.website = website
        self.trailers = trailers
        self.links = links
        self.behaviorHints = behaviorHints
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, name, poster, posterShape, background, logo
        case description, releaseInfo, imdbRating, genres, runtime, videos
        case cast, director, writer, year, country, awards, website
        case trailers, trailerStreams, links, behaviorHints
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        type = try container.decode(String.self, forKey: .type)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        poster = try container.decodeIfPresent(String.self, forKey: .poster)
        posterShape = try container.decodeIfPresent(String.self, forKey: .posterShape)
        background = try container.decodeIfPresent(String.self, forKey: .background)
        logo = try container.decodeIfPresent(String.self, forKey: .logo)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        releaseInfo = try container.decodeIfPresent(String.self, forKey: .releaseInfo)
        if let string = try? container.decodeIfPresent(String.self, forKey: .imdbRating) {
            imdbRating = string
        } else if let number = try? container.decodeIfPresent(Double.self, forKey: .imdbRating) {
            imdbRating = String(number)
        } else {
            imdbRating = nil
        }
        genres = try container.decodeIfPresent([String].self, forKey: .genres) ?? []
        runtime = try container.decodeIfPresent(String.self, forKey: .runtime)
        let lossyVideos = try container.decodeLossyArray(Video.self, forKey: .videos)
        videos = lossyVideos.elements
        videosSkipped = lossyVideos.skippedCount
        cast = try container.decodeIfPresent([String].self, forKey: .cast) ?? []
        if let directors = try? container.decodeIfPresent([String].self, forKey: .director) {
            director = directors
        } else if let one = try? container.decodeIfPresent(String.self, forKey: .director) {
            director = [one]
        } else {
            director = []
        }
        if let writers = try? container.decodeIfPresent([String].self, forKey: .writer) {
            writer = writers
        } else if let one = try? container.decodeIfPresent(String.self, forKey: .writer) {
            writer = [one]
        } else {
            writer = nil
        }
        if let yearString = try? container.decodeIfPresent(String.self, forKey: .year) {
            year = yearString
        } else if let yearInt = try? container.decodeIfPresent(Int.self, forKey: .year) {
            year = String(yearInt)
        } else {
            year = nil
        }
        country = try container.decodeIfPresent(String.self, forKey: .country)
        awards = try container.decodeIfPresent(String.self, forKey: .awards)
        website = try container.decodeIfPresent(String.self, forKey: .website)
        if let objects = try? container.decodeLossyElements(MetaTrailer.self, forKey: .trailers),
           !objects.isEmpty
        {
            trailers = objects
        } else if let streams = try? container.decodeLossyElements(Stream.self, forKey: .trailerStreams),
                  !streams.isEmpty
        {
            trailers = streams.compactMap { stream in
                if let ytId = stream.ytId {
                    return MetaTrailer(source: ytId, type: "Trailer")
                }
                if let url = stream.url {
                    return MetaTrailer(source: url, type: "Trailer")
                }
                return nil
            }
        } else if let streams = try? container.decodeLossyElements(Stream.self, forKey: .trailers) {
            trailers = streams.compactMap { stream in
                if let ytId = stream.ytId {
                    return MetaTrailer(source: ytId, type: "Trailer")
                }
                return nil
            }
        } else {
            trailers = []
        }
        links = (try? container.decodeLossyElements(MetaLink.self, forKey: .links)) ?? []
        behaviorHints = try container.decodeIfPresent(MetaBehaviorHints.self, forKey: .behaviorHints)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(type, forKey: .type)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(poster, forKey: .poster)
        try container.encodeIfPresent(posterShape, forKey: .posterShape)
        try container.encodeIfPresent(background, forKey: .background)
        try container.encodeIfPresent(logo, forKey: .logo)
        try container.encodeIfPresent(description, forKey: .description)
        try container.encodeIfPresent(releaseInfo, forKey: .releaseInfo)
        try container.encodeIfPresent(imdbRating, forKey: .imdbRating)
        try container.encodeIfPresent(genres, forKey: .genres)
        try container.encodeIfPresent(runtime, forKey: .runtime)
        try container.encode(videos, forKey: .videos)
        try container.encodeIfPresent(cast, forKey: .cast)
        try container.encodeIfPresent(director, forKey: .director)
        try container.encodeIfPresent(writer, forKey: .writer)
        try container.encodeIfPresent(year, forKey: .year)
        try container.encodeIfPresent(country, forKey: .country)
        try container.encodeIfPresent(awards, forKey: .awards)
        try container.encodeIfPresent(website, forKey: .website)
        try container.encodeIfPresent(trailers, forKey: .trailers)
        try container.encodeIfPresent(links, forKey: .links)
        try container.encodeIfPresent(behaviorHints, forKey: .behaviorHints)
    }

    public var asPreview: MetaPreview {
        MetaPreview(
            id: id,
            type: type,
            name: name,
            poster: poster,
            posterShape: posterShape,
            background: background,
            logo: logo,
            description: description,
            releaseInfo: releaseInfo,
            imdbRating: imdbRating,
            genres: genres,
            runtime: runtime
        )
    }
}

public struct CatalogResponse: Codable, Sendable, Equatable {
    public var metas: [MetaPreview]
    public var skippedCount: Int

    public init(metas: [MetaPreview] = [], skippedCount: Int = 0) {
        self.metas = metas
        self.skippedCount = skippedCount
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let lossy = try container.decodeLossyArray(MetaPreview.self, forKey: .metas)
        metas = lossy.elements
        skippedCount = lossy.skippedCount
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
