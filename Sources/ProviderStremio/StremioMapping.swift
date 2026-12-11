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
            title: season == 0 ? "Specials" : "Season \(season)",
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
        accountID: String?,
        now: Date = Date()
    ) -> MediaItem {
        let season = video.season ?? 0
        let released = video.released
        let isFuture = released.map { $0 > now } ?? false
        var media = MediaItem(
            id: video.id,
            title: video.title ?? "Episode \(video.episode ?? 0)",
            kind: .episode,
            overview: video.overview,
            parentTitle: seriesTitle,
            seasonNumber: video.season,
            episodeNumber: video.episode,
            seriesID: seriesID,
            seasonID: StremioSeasonID.make(seriesID: seriesID, season: season),
            releaseDate: isFuture ? nil : released,
            isPlayed: false,
            posterURL: url(video.thumbnail),
            providerIDs: providerIDs(for: video.id),
            sourceAccountID: accountID,
            locallyValidatedPlayableSource: !isFuture,
            scheduledAirDate: isFuture ? released : nil
        )
        if isFuture {
            media.hasBeenPlayed = false
            media.resumePosition = nil
            media.playedPercentage = nil
        }
        return media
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

    public static func accessibilityHint(for playability: PlayabilityClass) -> String? {
        blockReason(for: playability)
    }

    public static func version(
        from classified: ClassifiedStream,
        addonName: String?,
        index: Int
    ) -> MediaVersion {
        let stream = classified.stream
        let secondary = [stream.title ?? stream.description]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let primary = addonName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let labelParts = ([primary].compactMap { $0 } + secondary)
        let label = labelParts.joined(separator: "\n")
        let textBlob = [stream.name, stream.title, stream.description, stream.behaviorHints.filename]
            .compactMap { $0 }
            .joined(separator: " ")
        let dims = resolutionDimensions(from: textBlob)
        let idSeed = [
            addonName ?? "",
            stream.url ?? stream.ytId ?? stream.infoHash ?? stream.externalUrl ?? "\(index)",
            stream.name ?? "",
            stream.title ?? "",
        ].joined(separator: "|")
        return MediaVersion(
            id: "stremio-stream:\(stableHash(idSeed))",
            name: label.isEmpty ? (addonName ?? "Stream") : label,
            fileName: stream.behaviorHints.filename,
            width: dims?.width,
            height: dims?.height,
            sizeBytes: stream.behaviorHints.videoSize,
            isDefault: index == 0 && classified.playability.isPlayable,
            videoRange: hdrHint(from: textBlob),
            selectionBlockReason: blockReason(for: classified.playability)
        )
    }

    public static func subtitleTracks(
        from items: [SubtitleItem],
        addonName: String? = nil,
        startingID: Int = 1,
        preferredLanguages: [String] = []
    ) -> [MediaTrack] {
        let preferred = preferredLanguages.map { LanguageMatch.normalized($0) ?? $0.lowercased() }
        let mapped: [(track: MediaTrack, language: String?, url: String)] = items.enumerated().compactMap { offset, item in
            guard let remote = url(item.url) else { return nil }
            let language = LanguageMatch.normalized(item.lang)
            let languageLabel = language.flatMap { TrackLabeling.languageName(forCode: $0) }
                ?? item.lang
                ?? "Subtitle"
            let title: String
            if let addonName, !addonName.isEmpty {
                title = "\(addonName) — \(languageLabel)"
            } else {
                title = languageLabel
            }
            let track = MediaTrack(
                id: startingID + offset,
                kind: .subtitle,
                displayTitle: title,
                language: language,
                deliverySource: .publicHTTP(remote),
                isExternal: true
            )
            return (track, language?.lowercased(), remote.absoluteString)
        }
        var seen = Set<String>()
        let deduped = mapped.filter { entry in
            seen.insert("\(entry.language ?? "")|\(entry.url)").inserted
        }
        return deduped.sorted { lhs, rhs in
            let lRank = preferred.firstIndex(of: lhs.language ?? "") ?? Int.max
            let rRank = preferred.firstIndex(of: rhs.language ?? "") ?? Int.max
            if lRank != rRank { return lRank < rRank }
            return lhs.track.id < rhs.track.id
        }.map(\.track)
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

    public static func orderedSeasonNumbers(from videos: [Video]) -> [Int] {
        let seasons = Set(videos.compactMap(\.season))
        let regular = seasons.filter { $0 != 0 }.sorted()
        if seasons.contains(0) {
            return regular + [0]
        }
        return regular
    }

    public static func resolutionDimensions(from text: String) -> (width: Int, height: Int)? {
        let upper = text.uppercased()
        let table: [(String, Int, Int)] = [
            ("4320P", 7680, 4320), ("8K", 7680, 4320),
            ("2160P", 3840, 2160), ("4K", 3840, 2160),
            ("1440P", 2560, 1440),
            ("1080P", 1920, 1080),
            ("720P", 1280, 720),
            ("576P", 1024, 576),
            ("480P", 854, 480),
        ]
        for (token, width, height) in table where upper.contains(token) {
            return (width, height)
        }
        return nil
    }

    public static func hdrHint(from text: String) -> String? {
        let upper = text.uppercased()
        if upper.contains("DOLBY VISION") || (upper.contains("DV") && upper.contains("HDR")) {
            return "Dolby Vision"
        }
        if upper.contains("HDR10+") { return "HDR10+" }
        if upper.contains("HDR10") || upper.contains("HDR") { return "HDR" }
        return nil
    }

    private static func stableHash(_ value: String) -> String {
        var hash: UInt64 = 5381
        for byte in value.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return String(hash, radix: 16)
    }
}
