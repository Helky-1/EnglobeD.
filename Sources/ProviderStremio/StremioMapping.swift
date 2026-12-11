import CoreModels
import Foundation
import StremioKit

public enum StremioMapping {
    public static func mediaKind(for type: String) -> MediaItemKind {
        switch type.lowercased() {
        case "movie": return .movie
        case "series": return .series
        case "channel", "tv": return .video
        default: return .unknown
        }
    }

    public static func imdbID(from id: String) -> String? {
        let base = id.split(separator: ":", maxSplits: 1).first.map(String.init) ?? id
        guard base.hasPrefix("tt"), base.dropFirst(2).allSatisfy(\.isNumber) else { return nil }
        return base
    }

    public static func providerIDs(for id: String) -> [String: String] {
        guard let imdb = imdbID(from: id) else { return [:] }
        return [ProviderIDNamespace.imdb.canonicalKey: imdb]
    }

    public static func item(
        from preview: MetaPreview,
        libraryID: String? = nil,
        accountID: String? = nil
    ) -> MediaItem {
        MediaItem(
            id: preview.id,
            title: preview.name,
            kind: mediaKind(for: preview.type),
            overview: preview.description,
            productionYear: year(from: preview.releaseInfo),
            genres: preview.genres,
            runtime: runtimeSeconds(from: preview.runtime),
            posterURL: url(preview.poster),
            backdropURL: url(preview.background),
            logoURL: url(preview.logo),
            ratings: ratings(imdb: preview.imdbRating),
            providerIDs: providerIDs(for: preview.id),
            sourceAccountID: accountID,
            libraryID: libraryID
        )
    }

    public static func item(
        from detail: MetaDetail,
        libraryID: String? = nil,
        accountID: String? = nil
    ) -> MediaItem {
        var media = item(from: detail.asPreview, libraryID: libraryID, accountID: accountID)
        media.people = detail.cast.enumerated().map { index, name in
            MediaPerson(id: "cast:\(index):\(name)", name: name, kind: "Actor")
        } + detail.director.enumerated().map { index, name in
            MediaPerson(id: "director:\(index):\(name)", name: name, kind: "Director")
        }
        if media.kind == .series {
            let seasons = Set(detail.videos.compactMap(\.season))
            media.catalogSeasonCount = seasons.isEmpty ? nil : seasons.count
            media.catalogEpisodeCount = detail.videos.isEmpty ? nil : detail.videos.count
        }
        return media
    }

    public static func seasonItem(
        seriesID: String,
        seriesTitle: String,
        season: Int,
        accountID: String?
    ) -> MediaItem {
        MediaItem(
            id: StremioSeasonID.make(seriesID: seriesID, season: season),
            title: "Season \(season)",
            kind: .season,
            parentTitle: seriesTitle,
            seasonNumber: season,
            seriesID: seriesID,
            providerIDs: providerIDs(for: seriesID),
            sourceAccountID: accountID
        )
    }

    public static func episodeItem(
        from video: MetaVideo,
        seriesID: String,
        seriesTitle: String,
        accountID: String?
    ) -> MediaItem {
        let season = video.season ?? 0
        MediaItem(
            id: video.id,
            title: video.title ?? "Episode \(video.episode ?? 0)",
            kind: .episode,
            overview: video.overview,
            parentTitle: seriesTitle,
            seasonNumber: video.season,
            episodeNumber: video.episode,
            seriesID: seriesID,
            seasonID: StremioSeasonID.make(seriesID: seriesID, season: season),
            posterURL: url(video.thumbnail),
            providerIDs: providerIDs(for: video.id),
            sourceAccountID: accountID
        )
    }

    public static func item(
        from library: LibraryItem,
        accountID: String?
    ) -> MediaItem {
        let duration = TimeInterval(library.state.duration) / 1000
        let offset = TimeInterval(library.state.timeOffset) / 1000
        let progress: Double? = duration > 0 ? min(1, max(0, offset / duration)) : nil
        let played = library.state.flaggedWatched > 0 || (progress ?? 0) >= 0.9
        var media = MediaItem(
            id: library.state.videoId ?? library.id,
            title: library.name,
            kind: mediaKind(for: library.type),
            runtime: duration > 0 ? duration : nil,
            resumePosition: offset > 0 && !played ? offset : nil,
            playedPercentage: progress,
            isPlayed: played,
            hasBeenPlayed: played || library.state.timesWatched > 0,
            posterURL: url(library.poster),
            providerIDs: providerIDs(for: library.id),
            sourceAccountID: accountID,
            isFavorite: !library.removed,
            lastPlayedAt: parseDate(library.state.lastWatched) ?? parseDate(library.mtime)
        )
        if media.kind == .series, let videoID = library.state.videoId {
            media.id = videoID
            media.seriesID = library.id
        } else if media.kind == .episode {
            media.seriesID = imdbID(from: library.id) ?? library.id
        }
        return media
    }

    public static func blockReason(for playability: PlayabilityClass) -> String? {
        switch playability {
        case .directHTTP: return nil
        case .torrent: return "Torrent streams are not supported"
        case .youtube: return "YouTube streams are not supported"
        case .external: return "External links are not supported"
        case .unsupported: return "This stream cannot be played"
        }
    }

    public static func version(
        from classified: ClassifiedStream,
        addonName: String?,
        index: Int
    ) -> MediaVersion {
        let stream = classified.stream
        let titleParts = [stream.name, stream.title ?? stream.description]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let uniqueTitles = titleParts.reduce(into: [String]()) { result, part in
            if result.last != part { result.append(part) }
        }
        let label = ([addonName].compactMap { $0 } + uniqueTitles)
            .joined(separator: "\n")
        let idSeed = [
            addonName ?? "",
            stream.url ?? stream.ytId ?? stream.infoHash ?? stream.externalUrl ?? "\(index)",
            stream.name ?? "",
            stream.title ?? "",
        ].joined(separator: "|")
        return MediaVersion(
            id: "stremio-stream:\(idSeed.hashValue)",
            name: label.isEmpty ? (addonName ?? "Stream") : label,
            fileName: stream.behaviorHints.filename,
            sizeBytes: stream.behaviorHints.videoSize,
            isDefault: index == 0 && classified.playability.isPlayable,
            selectionBlockReason: blockReason(for: classified.playability)
        )
    }

    public static func subtitleTracks(from items: [SubtitleItem], startingID: Int = 1) -> [MediaTrack] {
        items.enumerated().compactMap { offset, item in
            guard let remote = url(item.url) else { return nil }
            let language = LanguageMatch.normalized(item.lang)
            let title = language.flatMap { TrackLabeling.languageName(forCode: $0) }
                ?? item.lang
                ?? "Subtitle"
            return MediaTrack(
                id: startingID + offset,
                kind: .subtitle,
                displayTitle: title,
                language: language,
                deliverySource: .publicHTTP(remote),
                isExternal: true
            )
        }
    }

    public static func url(_ string: String?) -> URL? {
        guard let string, let url = URL(string: string),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else { return nil }
        return url
    }

    public static func year(from releaseInfo: String?) -> Int? {
        guard let releaseInfo else { return nil }
        let digits = releaseInfo.prefix(while: { $0.isNumber })
        guard digits.count == 4, let year = Int(digits) else { return nil }
        return year
    }

    public static func runtimeSeconds(from runtime: String?) -> TimeInterval? {
        guard let runtime else { return nil }
        let numbers = runtime.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        if runtime.lowercased().contains("h"), numbers.count >= 2 {
            return TimeInterval(numbers[0] * 3600 + numbers[1] * 60)
        }
        if runtime.lowercased().contains("h"), let hours = numbers.first {
            return TimeInterval(hours * 3600)
        }
        if let minutes = numbers.first {
            return TimeInterval(minutes * 60)
        }
        return nil
    }

    public static func ratings(imdb: String?) -> [ExternalRating] {
        guard let imdb, let value = Double(imdb.replacingOccurrences(of: ",", with: ".")) else { return [] }
        return [ExternalRating(source: .imdb, value: value, scale: .outOfTen)]
    }

    public static func parseDate(_ value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        if let date = ISO8601DateFormatter().date(from: value) { return date }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value)
    }

    public static func progress(offsetMillis: Int64, durationMillis: Int64) -> Double? {
        guard durationMillis > 0 else { return nil }
        return min(1, max(0, Double(offsetMillis) / Double(durationMillis)))
    }
}
