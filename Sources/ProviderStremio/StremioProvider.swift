import CoreModels
import CoreNetworking
import Foundation
import StremioKit

/// Stremio cloud + addon catalog adapter behind `MediaProvider`.
public final class StremioProvider: MediaProvider, CapabilityReporting, WatchlistProviding, Sendable {
    public static let accountServerURL = URL(string: "https://api.strem.io/")!

    public let kind: ProviderKind = .stremio
    public let session: UserSession
    public var capabilities: ProviderCapability { [.video] }
    public var playbackInventoryRequiresEnrichment: Bool { true }
    public var searchesOnDevice: Bool { false }
    public var catalogIdentityRequiresEnrichment: Bool { true }

    private let context: ProviderResolutionContext
    private let transport: any HTTPTransport
    private let api: StremioAPIClient
    private let aggregator: AddonAggregator
    private let streams: StreamResolver
    private let preferenceStore: StremioAddonPreferenceStore
    private let progressReporter: StremioProgressReporter
    private let accountID: String
    private let profileID: String?

    private let addonsCache = StremioCacheBox<[AddonDescriptor]>()
    private let libraryCache = StremioCacheBox<[LibraryItem]>()
    private let metaCache = StremioCacheBox<[String: MetaDetail]>()
    private let streamCache = StremioStreamCache()

    public init(
        context: ProviderResolutionContext,
        transport: any HTTPTransport = URLSessionTransport(),
        preferenceStore: StremioAddonPreferenceStore = StremioAddonPreferenceStore(),
        progressMinimumInterval: TimeInterval = 45
    ) throws {
        guard context.session.server.provider == .stremio else { throw AppError.invalidResponse }
        self.context = context
        self.session = context.session
        self.accountID = context.accountID
        self.profileID = context.localMediaContext?.profileID
        self.transport = transport
        self.api = StremioAPIClient(transport: transport)
        self.aggregator = AddonAggregator(transport: transport)
        self.streams = StreamResolver(aggregator: aggregator)
        self.preferenceStore = preferenceStore
        self.progressReporter = StremioProgressReporter(minimumInterval: progressMinimumInterval)
    }

    public static func signIn(
        email: String,
        password: String,
        deviceID: String,
        transport: any HTTPTransport = URLSessionTransport()
    ) async throws -> UserSession {
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.isEmpty, !password.isEmpty else { throw AppError.invalidCredentials }
        do {
            let api = StremioAPIClient(transport: transport)
            let stremioSession = try await api.login(email: email, password: password)
            return makeUserSession(from: stremioSession, deviceID: deviceID)
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    /// Starts a Stremio device-link challenge for QR / short-code sign-in.
    public static func createLinkChallenge(
        transport: any HTTPTransport = URLSessionTransport()
    ) async throws -> StremioLinkChallenge {
        do {
            return try await StremioLinkClient(transport: transport).create()
        } catch let error as StremioError {
            throw error
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    /// One poll of a device-link code. Returns `nil` while still pending.
    public static func pollLinkChallenge(
        code: String,
        transport: any HTTPTransport = URLSessionTransport()
    ) async throws -> StremioLinkAuthKey? {
        do {
            switch try await StremioLinkClient(transport: transport).read(code: code) {
            case .pending:
                return nil
            case let .approved(auth):
                return auth
            }
        } catch let error as StremioError where error == .linkPending {
            return nil
        } catch let error as StremioError {
            throw error
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    /// Completes QR / link sign-in: resolves the user, then pulls the account addons.
    public static func completeLinkSignIn(
        authKey: String,
        deviceID: String,
        transport: any HTTPTransport = URLSessionTransport()
    ) async throws -> (session: UserSession, addons: [AddonDescriptor]) {
        do {
            let api = StremioAPIClient(transport: transport)
            let stremioSession = try await api.sessionFromAuthKey(authKey)
            let session = makeUserSession(from: stremioSession, deviceID: deviceID)
            let addons = try await api.addonCollectionGet(authKey: stremioSession.authKey, update: true)
            return (session, addons)
        } catch let error as StremioError {
            throw error
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    public static func signOut(authKey: String, transport: any HTTPTransport = URLSessionTransport()) async throws {
        do {
            try await StremioAPIClient(transport: transport).logout(authKey: authKey)
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    public static func fetchAddons(
        authKey: String,
        refresh: Bool = true,
        transport: any HTTPTransport = URLSessionTransport()
    ) async throws -> [AddonDescriptor] {
        do {
            return try await StremioAPIClient(transport: transport)
                .addonCollectionGet(authKey: authKey, update: refresh)
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    public static func makeUserSession(from stremioSession: StremioSession, deviceID: String) -> UserSession {
        UserSession(
            server: MediaServer(
                id: stremioSession.user.id,
                name: "Stremio",
                baseURL: accountServerURL,
                provider: .stremio
            ),
            userID: stremioSession.user.id,
            userName: stremioSession.user.email,
            avatarURL: StremioMapping.url(stremioSession.user.avatar),
            deviceID: deviceID,
            accessToken: stremioSession.authKey
        )
    }

    public static func makeSession(from stremioSession: StremioSession, deviceID: String) -> UserSession {
        makeUserSession(from: stremioSession, deviceID: deviceID)
    }

    // MARK: - Libraries / Home

    public func libraries() async throws -> [MediaLibrary] {
        let addons = try await enabledAddons()
        var libraries: [MediaLibrary] = []
        for addon in addons {
            for catalog in addon.manifest.catalogs {
                let id = StremioCatalogID(
                    transportURL: addon.transportUrl,
                    type: catalog.type,
                    catalogID: catalog.id
                )
                let title = [addon.manifest.name, catalog.name ?? catalog.id]
                    .compactMap { $0 }
                    .filter { !$0.isEmpty }
                    .joined(separator: " · ")
                libraries.append(MediaLibrary(
                    id: id.rawValue,
                    title: title.isEmpty ? catalog.id : title,
                    kind: StremioMapping.mediaKind(for: catalog.type),
                    imageURL: StremioMapping.url(addon.manifest.logo)
                ))
            }
        }
        return libraries
    }

    public func homeRowPage(_ feed: HomeRowFeed, startIndex: Int, limit: Int) async throws -> HomeRowPage {
        switch feed {
        case let .latest(libraryIDs):
            guard let libraryID = libraryIDs?.first, let catalog = StremioCatalogID(rawValue: libraryID) else {
                return try await homeRowPrefixPage(feed, startIndex: startIndex, limit: limit)
            }
            return try await catalogPage(catalog, startIndex: startIndex, limit: limit)
        default:
            return try await homeRowPrefixPage(feed, startIndex: startIndex, limit: limit)
        }
    }

    public func continueWatching(limit: Int) async throws -> [MediaItem] {
        let items = try await libraryItems(force: false)
        var results: [MediaItem] = []
        for entry in items where !entry.removed {
            let progress = StremioMapping.progress(
                offsetMillis: entry.state.timeOffset,
                durationMillis: entry.state.duration
            )
            if entry.state.timeOffset > 0, (progress ?? 0) < 0.95 {
                results.append(StremioMapping.item(from: entry, accountID: accountID))
                continue
            }
            if entry.type.lowercased() == "series",
               (progress ?? 0) >= 0.9 || entry.state.flaggedWatched > 0,
               let next = try await nextEpisode(after: entry) {
                results.append(next)
            }
        }
        if limit == Int.max { return results }
        return Array(results.prefix(max(0, limit)))
    }

    public func latest(limit: Int) async throws -> [MediaItem] {
        let libraries = try await libraries()
        var items: [MediaItem] = []
        var seen = Set<String>()
        for library in libraries.prefix(6) {
            guard let catalog = StremioCatalogID(rawValue: library.id) else { continue }
            let page = try await catalogPage(catalog, startIndex: 0, limit: min(20, limit))
            for item in page.items where seen.insert(item.id).inserted {
                items.append(item)
                if items.count >= limit { return items }
            }
        }
        return items
    }

    public func item(id: String) async throws -> MediaItem {
        let detail = try await metaDetail(for: id)
        var media = StremioMapping.item(from: detail, accountID: accountID)
        if let library = try await libraryItems(force: false).first(where: {
            $0.id == id || $0.state.videoId == id
        }) {
            let mapped = StremioMapping.item(from: library, accountID: accountID)
            media.resumePosition = mapped.resumePosition
            media.playedPercentage = mapped.playedPercentage
            media.isPlayed = mapped.isPlayed
            media.hasBeenPlayed = mapped.hasBeenPlayed
            media.isFavorite = mapped.isFavorite
            media.lastPlayedAt = mapped.lastPlayedAt
        }
        return media
    }

    public func playbackItem(id: String) async throws -> MediaItem {
        var media = try await item(id: id)
        let type = media.kind == .episode || media.kind == .series ? "series" : "movie"
        if media.kind == .episode { /* keep series stream type */ }
        let streamType = media.kind == .movie ? "movie" : (media.kind == .series ? "series" : type)
        let resolvedType = media.kind == .episode ? "series" : streamType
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

    private func cachedStreams(type: String, id: String) async throws -> AggregatedStreams {
        if let cached = await streamCache.read(id) { return cached }
        return try await resolveStreams(type: type, id: id)
    }

    public func children(of itemID: String) async throws -> [MediaItem] {
        if let season = StremioSeasonID.parse(itemID) {
            return try await episodes(inSeason: itemID, ofSeries: season.seriesID)
        }
        let detail = try await metaDetail(for: itemID)
        guard StremioMapping.mediaKind(for: detail.type) == .series else { return [] }
        let seasons = Set(detail.videos.compactMap(\.season)).sorted()
        return seasons.map {
            StremioMapping.seasonItem(
                seriesID: detail.id,
                seriesTitle: detail.name,
                season: $0,
                accountID: accountID
            )
        }
    }

    public func episodes(inSeason seasonID: String, ofSeries seriesID: String) async throws -> [MediaItem] {
        let seasonNumber = StremioSeasonID.parse(seasonID)?.season
            ?? Int(seasonID.split(separator: "=").last.map(String.init) ?? "")
        guard let seasonNumber else { throw AppError.notFound }
        let detail = try await metaDetail(for: seriesID)
        return detail.videos
            .filter { $0.season == seasonNumber }
            .sorted { ($0.episode ?? 0) < ($1.episode ?? 0) }
            .map {
                StremioMapping.episodeItem(
                    from: $0,
                    seriesID: detail.id,
                    seriesTitle: detail.name,
                    accountID: accountID
                )
            }
    }

    public func items(in containerID: String, kind: MediaItemKind, page: PageRequest) async throws -> MediaPage {
        if let catalog = StremioCatalogID(rawValue: containerID) {
            let row = try await catalogPage(catalog, startIndex: page.startIndex, limit: page.limit)
            return MediaPage(
                items: row.items,
                startIndex: page.startIndex,
                totalCount: row.totalCountHint ?? (page.startIndex + row.items.count + (row.nextOffset == nil ? 0 : 1))
            )
        }
        let children = try await children(of: containerID)
        return MediaPage(
            items: Array(children.dropFirst(page.startIndex).prefix(page.limit)),
            startIndex: page.startIndex,
            totalCount: children.count
        )
    }

    public func search(query: String, limit: Int) async throws -> [MediaItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let addons = try await enabledAddons()
        var results: [MediaItem] = []
        var seen = Set<String>()
        for addon in addons {
            for catalog in addon.manifest.catalogs where catalog.extra.contains(where: {
                $0.name == "search" && !$0.isRequired
            }) || catalog.extra.contains(where: { $0.name == "search" }) {
                do {
                    let client = AddonClient(transportURL: addon.transportUrl, transport: transport)
                    let metas = try await client.catalog(
                        type: catalog.type,
                        id: catalog.id,
                        extra: ["search": trimmed]
                    )
                    for meta in metas where seen.insert(meta.id).inserted {
                        results.append(StremioMapping.item(from: meta, accountID: accountID))
                        if results.count >= limit { return results }
                    }
                } catch {
                    continue
                }
            }
        }
        return results
    }

    public func trailers(for itemID: String) async throws -> [MediaItem] { [] }

    public func imageURL(itemID: String, kind: ImageKind, maxWidth: Int?) -> URL? {
        nil
    }

    // MARK: - Playback

    public func playbackInfo(for itemID: String) async throws -> PlaybackRequest {
        try await playbackInfo(for: itemID, mediaSourceID: nil, forceTranscode: false)
    }

    public func playbackInfo(
        for itemID: String, mediaSourceID: String?, forceTranscode: Bool
    ) async throws -> PlaybackRequest {
        _ = forceTranscode
        let media = try await playbackItem(id: itemID)
        let type = media.kind == .movie ? "movie" : "series"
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
            httpHeaders: classified.stream.playerRequestHeaders
        )
        let extras = try await addonSubtitleTracks(for: itemID, startingID: request.subtitleTracks.count + 1)
        request.subtitleTracks.append(contentsOf: extras)
        return request
    }

    public func subtitleTracks(forItemID itemID: String) async throws -> [MediaTrack] {
        let media = try await playbackItem(id: itemID)
        let type = media.kind == .movie ? "movie" : "series"
        let aggregated = try await cachedStreams(type: type, id: itemID)
        let streamSubs = aggregated.groups.flatMap(\.streams).flatMap(\.stream.subtitles)
        var tracks = StremioMapping.subtitleTracks(from: streamSubs)
        tracks.append(contentsOf: try await addonSubtitleTracks(for: itemID, startingID: tracks.count + 1))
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
        }
        if let existing,
           existing.state.timeOffset > offsetMillis,
           !force || event == .progress {
            // Never replace a more advanced remote progress without a real pause/stop write
            // that is still behind — skip regressions on periodic ticks.
            if event == .progress { return }
        }
        var state = existing?.state ?? LibraryItemState()
        if existing.map({ $0.state.timeOffset <= offsetMillis }) ?? true || force {
            state.timeOffset = offsetMillis
        }
        if durationMillis > 0 { state.duration = durationMillis }
        state.lastWatched = ISO8601DateFormatter().string(from: Date())
        state.videoId = progress.itemID
        if watched {
            state.flaggedWatched = 1
            state.timesWatched = max(1, state.timesWatched)
        }
        let libraryID = existing?.id ?? (StremioMapping.imdbID(from: progress.itemID) ?? progress.itemID)
        let update = LibraryItem(
            id: libraryID,
            name: media?.title ?? existing?.name ?? progress.itemID,
            type: media.map { $0.kind == .movie ? "movie" : "series" } ?? existing?.type ?? "movie",
            poster: media?.posterURL?.absoluteString ?? existing?.poster,
            mtime: state.lastWatched,
            removed: existing?.removed ?? false,
            temp: existing?.temp ?? false,
            state: state
        )
        if let flush = await progressReporter.consider(update, force: force) {
            try await putLibrary([flush])
        }
    }

    // MARK: - Watchlist

    public func setWatchlisted(_ on: Bool, item: MediaItem) async throws {
        let existing = try await libraryItems(force: false).first { $0.id == item.id }
        let update = LibraryItem(
            id: item.id,
            name: item.title,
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
            .filter { !$0.removed }
            .map { StremioMapping.item(from: $0, accountID: accountID) }
    }

    // MARK: - Addon preferences API (FeatureStremio)

    public func accountAddons(forceRefresh: Bool = false) async throws -> [AddonDescriptor] {
        try await loadAddons(force: forceRefresh)
    }

    public func logout() async throws {
        try await Self.signOut(authKey: session.accessToken, transport: transport)
    }

    // MARK: - Internals

    private func authKey() throws -> String {
        let token = session.accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { throw AppError.unauthorized }
        return token
    }

    private func loadAddons(force: Bool) async throws -> [AddonDescriptor] {
        if !force, let cached = await addonsCache.get() { return cached }
        do {
            let addons = try await api.addonCollectionGet(authKey: try authKey(), update: true)
            await addonsCache.set(addons)
            return addons
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    private func enabledAddons() async throws -> [AddonDescriptor] {
        let addons = try await loadAddons(force: false)
        let prefs = StremioAddonPreferences.merged(
            saved: preferenceStore.load(accountID: accountID, profileID: profileID),
            descriptors: addons
        )
        let enabled = Set(prefs.enabledTransportURLs(from: addons))
        return prefs.ordered.compactMap { entry in
            guard enabled.contains(entry.transportURL),
                  let addon = addons.first(where: { $0.transportUrl == entry.transportURL }),
                  !addon.manifest.behaviorHints.configurationRequired else { return nil }
            return addon
        }
    }

    private func libraryItems(force: Bool) async throws -> [LibraryItem] {
        if !force, let cached = await libraryCache.get() { return cached }
        do {
            let items = try await api.libraryItems(authKey: try authKey())
            await libraryCache.set(items)
            return items
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    private func putLibrary(_ items: [LibraryItem]) async throws {
        do {
            try await api.putLibraryItems(authKey: try authKey(), items)
            var current = (try? await libraryItems(force: false)) ?? []
            for item in items {
                if let index = current.firstIndex(where: { $0.id == item.id }) {
                    current[index] = item
                } else {
                    current.append(item)
                }
            }
            await libraryCache.set(current)
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    private func metaDetail(for id: String) async throws -> MetaDetail {
        if let cached = await metaCache.get()?[id] { return cached }
        let addons = try await enabledAddons()
        // Prefer series for episode-shaped ids (`tt…:s:e`); otherwise probe both.
        let typeOrder: [String] = id.contains(":")
            ? ["series", "movie", "channel"]
            : ["movie", "series", "channel"]
        var lastError: Error?
        for addon in addons {
            let client = AddonClient(transportURL: addon.transportUrl, transport: transport)
            for type in typeOrder {
                do {
                    let detail = try await client.meta(type: type, id: id)
                    var map = await metaCache.get() ?? [:]
                    map[id] = detail
                    await metaCache.set(map)
                    return detail
                } catch {
                    lastError = error
                }
            }
        }
        throw StremioErrorMapping.appError(from: lastError ?? AppError.notFound)
    }

    private func catalogPage(
        _ catalog: StremioCatalogID, startIndex: Int, limit: Int
    ) async throws -> HomeRowPage {
        let client = AddonClient(transportURL: catalog.transportURL, transport: transport)
        let extra: [String: String] = startIndex > 0 ? ["skip": String(startIndex)] : [:]
        do {
            let metas = try await client.catalog(type: catalog.type, id: catalog.catalogID, extra: extra)
            let items = metas.prefix(limit).map {
                StremioMapping.item(from: $0, libraryID: catalog.rawValue, accountID: accountID)
            }
            let next = metas.count >= limit ? startIndex + items.count : nil
            return HomeRowPage(
                items: Array(items),
                nextOffset: next,
                totalCountHint: next == nil ? startIndex + items.count : nil
            )
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    private func resolveStreams(type: String, id: String) async throws -> AggregatedStreams {
        let addons = try await enabledAddons().map(\.transportUrl)
        let aggregated = await streams.resolve(addons: addons, type: type, id: id)
        await streamCache.write(id, aggregated)
        return aggregated
    }

    private func addonSubtitleTracks(for itemID: String, startingID: Int) async throws -> [MediaTrack] {
        guard let imdb = StremioMapping.imdbID(from: itemID) else { return [] }
        let addons = try await enabledAddons()
        var items: [SubtitleItem] = []
        for addon in addons where addon.manifest.resources.contains(where: { $0.resourceName == "subtitles" }) {
            let client = AddonClient(transportURL: addon.transportUrl, transport: transport)
            for type in ["movie", "series"] {
                do {
                    let found = try await client.subtitles(type: type, id: imdb)
                    items.append(contentsOf: found)
                } catch {
                    continue
                }
            }
        }
        return StremioMapping.subtitleTracks(from: items, startingID: startingID)
    }

    private func nextEpisode(after entry: LibraryItem) async throws -> MediaItem? {
        guard let videoID = entry.state.videoId else { return nil }
        let detail = try await metaDetail(for: entry.id)
        let ordered = detail.videos.sorted {
            ($0.season ?? 0, $0.episode ?? 0) < ($1.season ?? 0, $1.episode ?? 0)
        }
        guard let index = ordered.firstIndex(where: { $0.id == videoID }),
              index + 1 < ordered.count else { return nil }
        return StremioMapping.episodeItem(
            from: ordered[index + 1],
            seriesID: detail.id,
            seriesTitle: detail.name,
            accountID: accountID
        )
    }
}

private actor StremioCacheBox<Value: Sendable> {
    private var value: Value?

    func get() -> Value? { value }
    func set(_ value: Value?) { self.value = value }
}

private actor StremioStreamCache {
    private var values: [String: AggregatedStreams] = [:]

    func read(_ id: String) -> AggregatedStreams? { values[id] }
    func write(_ id: String, _ streams: AggregatedStreams) { values[id] = streams }
}
