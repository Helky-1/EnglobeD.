import CoreModels
import Foundation
import StremioKit

extension StremioProvider {
    public func playbackItem(id: String) async throws -> MediaItem {
        var media = try await item(id: id)
        let resolvedType = streamType(for: media)
        let aggregated = try await resolveStreams(type: resolvedType, id: id)
        var versions: [MediaVersion] = []
        var index = 0
        for group in aggregated.groups {
            for classified in group.streams {
                versions.append(StremioMapping.version(
                    from: classified,
                    addonName: group.addonName,
                    index: index
                ))
                index += 1
            }
        }
        media.versions = versions
        await streamCache.write(id, aggregated)
        return media
    }

    public func playbackInfo(for itemID: String) async throws -> PlaybackRequest {
        try await playbackInfo(for: itemID, mediaSourceID: nil, forceTranscode: false)
    }

    public func playbackInfo(
        for itemID: String, mediaSourceID: String?, forceTranscode: Bool
    ) async throws -> PlaybackRequest {
        _ = forceTranscode
        let media = try await playbackItem(id: itemID)
        let type = streamType(for: media)
        let aggregated = try await cachedStreams(type: type, id: itemID)
        let flat = aggregated.groups.flatMap { group in
            group.streams.map { (group.addonName, $0) }
        }
        let classified: ClassifiedStream
        if let mediaSourceID,
           let match = zip(media.versions, flat).first(where: { $0.0.id == mediaSourceID })?.1.1 {
            classified = match
        } else if let playable = StreamResolver.firstPlayable(in: aggregated.groups) {
            classified = playable
        } else {
            throw AppError.notFound
        }
        guard classified.playability.isPlayable,
              let urlString = classified.stream.url,
              let url = URL(string: urlString) else {
            throw AppError.notFound
        }
        var request = PlaybackRequest(
            item: media,
            streamURL: url,
            subtitleTracks: StremioMapping.subtitleTracks(from: classified.stream.subtitles),
            startPosition: media.resumePosition ?? 0,
            sourceProvider: .stremio,
            serverName: session.server.name,
            sourceFileName: classified.stream.behaviorHints.filename,
            httpHeaders: classified.requestHeaders.isEmpty
                ? classified.stream.playerRequestHeaders
                : classified.requestHeaders
        )
        let extras = try await addonSubtitleTracks(
            for: itemID,
            type: type,
            hints: classified.stream.behaviorHints,
            startingID: request.subtitleTracks.count + 1
        )
        request.subtitleTracks.append(contentsOf: extras)
        return request
    }

    public func subtitleTracks(forItemID itemID: String) async throws -> [MediaTrack] {
        let media = try await item(id: itemID)
        let type = streamType(for: media)
        let aggregated = try await cachedStreams(type: type, id: itemID)
        let streamSubs = aggregated.groups.flatMap(\.streams).flatMap(\.stream.subtitles)
        var tracks = StremioMapping.subtitleTracks(from: streamSubs)
        let hints = aggregated.groups.flatMap(\.streams).first?.stream.behaviorHints
            ?? StreamBehaviorHints()
        tracks.append(contentsOf: try await addonSubtitleTracks(
            for: itemID,
            type: type,
            hints: hints,
            startingID: tracks.count + 1
        ))
        return tracks
    }

    public func reportPlayback(_ progress: PlaybackProgress, event: PlaybackEvent) async throws {
        let force = event == .pause || event == .stop || event == .start
        let media = try? await item(id: progress.itemID)
        let durationMillis = Int64((progress.durationSeconds ?? media?.runtime ?? 0) * 1000)
        let offsetMillis = Int64(progress.positionSeconds * 1000)
        let watched = durationMillis > 0 && Double(offsetMillis) / Double(durationMillis) >= 0.9
        let existing = try await libraryItems(force: false).first {
            $0.id == progress.itemID || $0.state.videoId == progress.itemID
                || ($0.type.lowercased() == "series" && ($0.state.videoId == progress.itemID || $0.id == media?.seriesID))
        }

        if let existing,
           existing.state.timeOffset > offsetMillis,
           event == .progress {
            // Never replace a more advanced remote progress on periodic ticks.
            return
        }

        var state = existing?.state ?? LibraryItemState()
        if existing.map({ $0.state.timeOffset <= offsetMillis }) ?? true || force {
            let delta = max(0, offsetMillis - state.timeOffset)
            state.timeOffset = offsetMillis
            if delta > 0 {
                state.timeWatched += delta
                state.overallTimeWatched += delta
            }
        }
        if durationMillis > 0 { state.duration = durationMillis }
        state.lastWatched = ISO8601DateFormatter().string(from: Date())
        if media?.kind == .episode || media?.seriesID != nil {
            state.videoId = progress.itemID
        } else {
            state.videoId = progress.itemID
        }
        if watched {
            if state.flaggedWatched == 0 {
                state.timesWatched = max(1, state.timesWatched + 1)
            }
            state.flaggedWatched = 1
        }

        let libraryID: String
        if media?.kind == .episode {
            libraryID = existing?.id ?? media?.seriesID ?? StremioMapping.imdbID(from: progress.itemID) ?? progress.itemID
        } else {
            libraryID = existing?.id ?? (StremioMapping.imdbID(from: progress.itemID) ?? progress.itemID)
        }

        var update = existing ?? LibraryItem(
            id: libraryID,
            name: media?.title ?? progress.itemID,
            type: media.map { $0.kind == .movie ? "movie" : "series" } ?? "movie"
        )
        update.id = libraryID
        update.name = media?.seriesID != nil
            ? (media?.parentTitle ?? media?.title ?? update.name)
            : (media?.title ?? update.name)
        update.type = media.map { $0.kind == .movie ? "movie" : "series" } ?? update.type
        update.poster = media?.posterURL?.absoluteString ?? update.poster
        update.mtime = state.lastWatched
        update.removed = existing?.removed ?? false
        update.temp = existing?.temp ?? false
        update.state = state

        if let flush = await progressReporter.consider(update, force: force || event == .stop) {
            try await putLibrary([flush])
        }
    }

    public func setWatchlisted(_ on: Bool, item: MediaItem) async throws {
        let existing = try await libraryItems(force: false).first { $0.id == item.id || $0.id == item.seriesID }
        let update = LibraryItem(
            id: item.kind == .episode ? (item.seriesID ?? item.id) : item.id,
            name: item.kind == .episode ? (item.parentTitle ?? item.title) : item.title,
            type: item.kind == .movie ? "movie" : "series",
            poster: item.posterURL?.absoluteString ?? existing?.poster,
            mtime: ISO8601DateFormatter().string(from: Date()),
            removed: !on,
            temp: false,
            state: existing?.state ?? LibraryItemState()
        )
        try await putLibrary([update])
    }

    public func watchlist() async throws -> [MediaItem] {
        try await libraryItems(force: false)
            .filter { !$0.removed && !$0.temp }
            .map { StremioMapping.item(from: $0, accountID: accountID) }
    }

    func streamType(for media: MediaItem) -> String {
        switch media.kind {
        case .movie: return "movie"
        case .episode, .series, .season: return "series"
        default: return "movie"
        }
    }
}
