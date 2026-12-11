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
    public var sharesLibraryInventoryAcrossProfiles: Bool { false }

    let context: ProviderResolutionContext
    let transport: any HTTPTransport
    let api: StremioAPIClient
    let aggregator: AddonAggregator
    let streams: StreamResolver
    let preferenceStore: StremioAddonPreferenceStore
    let progressReporter: StremioProgressReporter
    let accountID: String
    let profileID: String?

    let addonsCache = StremioCacheBox<[AddonDescriptor]>()
    let libraryCache = StremioCacheBox<[LibraryItem]>()
    let metaCache = StremioCacheBox<[String: MetaDetail]>()
    let streamCache = StremioStreamCache()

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
                id: stremioSession.user.id ?? stremioSession.user.email ?? deviceID,
                name: "Stremio",
                baseURL: accountServerURL,
                provider: .stremio
            ),
            userID: stremioSession.user.id ?? stremioSession.user.email ?? deviceID,
            userName: stremioSession.user.email ?? "Stremio",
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
        var movie: [MediaLibrary] = []
        var series: [MediaLibrary] = []
        var other: [MediaLibrary] = []
        for addon in addons {
            for catalog in AddonCapabilities.catalogs(forHome: addon.manifest) {
                let id = StremioCatalogID(
                    transportURL: addon.transportUrl,
                    type: catalog.type,
                    catalogID: catalog.id
                )
                let title = [addon.manifest.name, catalog.name ?? catalog.id]
                    .compactMap { $0 }
                    .filter { !$0.isEmpty }
                    .joined(separator: " · ")
                let library = MediaLibrary(
                    id: id.rawValue,
                    title: title.isEmpty ? catalog.id : title,
                    kind: StremioMapping.mediaKind(for: catalog.type),
                    imageURL: StremioMapping.url(addon.manifest.logo)
                )
                switch catalog.type.lowercased() {
                case "movie": movie.append(library)
                case "series": series.append(library)
                default: other.append(library)
                }
            }
        }
        return movie + series + other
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
        let eligible = items
            .filter { !$0.removed && !$0.temp }
            .sorted { lhs, rhs in
                let left = StremioMapping.parseDate(lhs.state.lastWatched)
                    ?? StremioMapping.parseDate(lhs.mtime)
                    ?? .distantPast
                let right = StremioMapping.parseDate(rhs.state.lastWatched)
                    ?? StremioMapping.parseDate(rhs.mtime)
                    ?? .distantPast
                return left > right
            }

        var results: [MediaItem] = []
        for entry in eligible {
            let progress = StremioMapping.progress(
                offsetMillis: entry.state.timeOffset,
                durationMillis: entry.state.duration
            )
            if entry.state.timeOffset > 0,
               entry.state.duration > 0,
               (progress ?? 0) < 0.95 {
                results.append(StremioMapping.item(from: entry, accountID: accountID))
                continue
            }
            if entry.type.lowercased() == "series",
               (progress ?? 0) >= 0.9 || entry.state.flaggedWatched > 0,
               let next = try await nextEpisode(after: entry),
               next.locallyValidatedPlayableSource {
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
        StremioMetadataEnrichment.seedingProviderIDs(on: &media)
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

    public func children(of itemID: String) async throws -> [MediaItem] {
        if let season = StremioSeasonID.parse(itemID) {
            return try await episodes(inSeason: itemID, ofSeries: season.seriesID)
        }
        let detail = try await metaDetail(for: itemID)
        guard StremioMapping.mediaKind(for: detail.type) == .series else { return [] }
        return StremioMapping.orderedSeasonNumbers(from: detail.videos).map {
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
        await aggregator.updateAddons(addons)
        let aggregated = await aggregator.search(query: trimmed)
        var results: [MediaItem] = []
        var seen = Set<String>()
        for meta in aggregated.items where seen.insert(meta.id).inserted {
            results.append(StremioMapping.item(from: meta, accountID: accountID))
            if results.count >= limit { break }
        }
        // Partial success: failures are isolated by the aggregator; return what we have.
        return results
    }

    public func trailers(for itemID: String) async throws -> [MediaItem] { [] }
    public func extras(for itemID: String) async throws -> [MediaExtra] { [] }
    public func themeMusic(for itemID: String) async throws -> ThemeMusic? { nil }

    public func imageURL(itemID: String, kind: ImageKind, maxWidth: Int?) -> URL? {
        _ = maxWidth
        guard let detail = metaCacheSync(itemID) else { return nil }
        switch kind {
        case .primary:
            return StremioMapping.url(detail.poster)
        case .backdrop, .thumb:
            return StremioMapping.url(detail.background) ?? StremioMapping.url(detail.poster)
        case .logo:
            return StremioMapping.url(detail.logo)
        }
    }

    public func ownsPersistedImageURL(_ persistedURL: URL) -> Bool {
        guard let scheme = persistedURL.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    public func accountAddons(forceRefresh: Bool = false) async throws -> [AddonDescriptor] {
        try await loadAddons(force: forceRefresh)
    }

    public func logout() async throws {
        try await Self.signOut(authKey: session.accessToken, transport: transport)
    }

    /// Progressive stream groups for the version picker UI.
    public func resolveStreamGroups(type: String, id: String) async -> AsyncStream<AddonStreams> {
        let addons = (try? await enabledAddons()) ?? []
        await aggregator.updateAddons(addons)
        return await streams.resolveStream(type: type, id: id)
    }
}
