import CoreModels
import CoreUI
@testable import FeaturePlayback
import SwiftUI
import UIKit
import FeatureHomeCore
@testable import FeatureHome

/// Real production views with deterministic, local-only disc data for visual review.
@MainActor
struct DiscReviewFixture: View {
    @State private var fixture = DiscReviewState()

    var body: some View {
        Group {
            if fixture.scenario == "detail-atlas" { AtlasRoot() } else if fixture.scenario.hasPrefix("detail") {
                DiscReviewDetail(item: fixture.item, isHome: fixture.scenario == "detail-home-resume")
                .environment(\.discPlaybackDefault,
                              fixture.scenario == "detail-menu-default" ? .openMenu : .playVideo)
            } else {
                player
            }
        }
        .background(.black)
        .environment(\.themePalette, .dark)
        .environment(\.colorScheme, .dark)
        .environment(\.locale, Locale(identifier: "en_US"))
        .preferredColorScheme(.dark)
    }

    @MainActor
    private struct DiscReviewDetail: View {
        let item: MediaItem
        let isHome: Bool
        @State private var trailer = HeroTrailerController()
        @State private var background = HeroBackgroundSettingsModel(store: InMemoryHeroBackgroundSettingsStore())

        var body: some View {
            DetailHeroView(
                item: item, spoilerSettings: .default, playTitle: "Play", onPlay: {}, onPlayDisc: { _ in }
            )
            .environment(trailer)
            .environment(background)
        }
    }

    @MainActor
    private final class DiscReviewActions: MediaItemActionHandling {
        func actions(for item: MediaItem, context: MediaItemActionContext) -> [MediaItemAction] {
            [.addToWatchlist, .markWatched]
        }
        func perform(_ action: MediaItemAction, on item: MediaItem, context: MediaItemActionContext) {}
    }

    private var player: some View {
        ZStack {
            PlayerView(viewModel: fixture.player)
        }
        .onChange(of: fixture.player.phase) { _, phase in
            if phase == .ready, fixture.scenario == "videos" { fixture.player.showsDiscVideos = true }
        }
    }
}

@MainActor
private final class DiscReviewState {
    let scenario: String
    let opensMenu: Bool
    let item: MediaItem
    let engine: DiscReviewEngine
    let player: PlayerViewModel

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let index = arguments.firstIndex(of: "--disc-review-fixture")
        scenario = index.flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil } ?? "menu"
        opensMenu = ["menu", "failure", "loading", "notice"].contains(scenario)
        var version = MediaVersion(id: "disc", container: "bdmv")
        version.discMenuAvailability = scenario == "detail-unavailable" ? .unavailable(.unsupportedRuntime) : .unknown
        item = MediaItem(id: "disc-review", title: "Original disc fixture", kind: .movie,
                         runtime: 7200, resumePosition: scenario.hasSuffix("-resume") ? 600 : nil,
                         allowsTitleBasedMetadataMatching: false, versions: [version])
        engine = DiscReviewEngine(scenario: scenario, opensMenu: opensMenu)
        var settings = PlaybackSettings.default
        settings.discPlayback = opensMenu ? .openMenu : .playVideo
        settings.fadeOnDynamicRangeChange = false
        settings.fadeOnFrameRateChange = false
        settings.useCommunityMarkers = false
        let engine = engine
        player = PlayerViewModel(
            provider: DiscReviewProvider(movie: item), itemID: item.id,
            playbackSettings: settings,
            engineFactory: .init(makeNative: { _ in engine }, makePlozzigen: { engine })
        )
    }
}

@MainActor
private final class DiscReviewEngine: VideoEngine {
    let displayName = "Local visual-review fixture"
    let status: VideoEngineStatus = .ready
    var isPaused = true
    let hasPresentedVideoFrame: Bool
    let currentTime: TimeInterval = 720
    let duration: TimeInterval = 7200
    let furthestObservedPosition: TimeInterval = 720
    let audioTracks: [MediaTrack] = []
    let subtitleTracks: [MediaTrack] = []
    var discMenu: DiscMenuPlaybackState?
    var onProgress: (@MainActor () -> Void)?
    var onFailure: (@MainActor (AppError) -> Void)?
    var onEnded: (@MainActor () -> Void)?
    var onTracksChanged: (@MainActor () -> Void)?
    var onProbedSourceFactsChanged: (@MainActor (EngineProbedSourceFacts) -> Void)?
    var onSubtitleCues: (@MainActor ([SubtitleCue]) -> Void)?
    var onSecondarySubtitleCues: (@MainActor ([SubtitleCue]) -> Void)?
    private let surface = UIView()

    init(scenario: String, opensMenu: Bool) {
        hasPresentedVideoFrame = scenario != "loading"
        surface.backgroundColor = UIColor(red: 0.035, green: 0.07, blue: 0.1, alpha: 1)
        if opensMenu {
            let state = DiscMenuPlaybackState()
            state.isActive = true
            state.isOpening = scenario == "loading"
            state.hasPresentedVideoFrame = hasPresentedVideoFrame
            state.isFirstPlay = scenario == "loading"
            state.isMenuVisible = scenario == "menu"
            if scenario == "failure" { state.failure = "This disc's menu format is not supported" }
            if scenario == "notice" { state.audioSelectionUnavailable = true }
            discMenu = state
        }
    }

    func load(request: PlaybackRequest, startPosition: TimeInterval) async {}
    func play() { isPaused = false }
    func pause() { isPaused = true }
    func seek(to seconds: TimeInterval) async {}
    func stop() {}
    func selectAudioTrack(_ track: MediaTrack?) {}
    func selectSubtitleTrack(_ track: MediaTrack?) {}
    func makeVideoOutputView() -> UIView { surface }
    func discVideos() async throws -> [DiscVideo] {
        [
            .init(playlist: 800, duration: 7200, chapterCount: 18),
            .init(playlist: 801, duration: 7440, chapterCount: 19),
            .init(playlist: 12, duration: 840, chapterCount: 3)
        ]
    }
}

private struct DiscReviewProvider: MediaProvider {
    let movie: MediaItem
    let kind = ProviderKind.jellyfin
    let session = UserSession(
        server: .init(id: "fixture", name: "Fixture", baseURL: URL(string: "https://fixture.invalid")!,
                      provider: .jellyfin),
        userID: "fixture", userName: "Fixture", deviceID: "fixture", accessToken: "fixture"
    )
    func libraries() async throws -> [MediaLibrary] { [] }
    func continueWatching(limit: Int) async throws -> [MediaItem] { [] }
    func latest(limit: Int) async throws -> [MediaItem] { [] }
    func item(id: String) async throws -> MediaItem { movie }
    func children(of itemID: String) async throws -> [MediaItem] { [] }
    func search(query: String, limit: Int) async throws -> [MediaItem] { [] }
    func items(in containerID: String, kind: MediaItemKind, page: PageRequest) async throws -> MediaPage {
        .init(items: [], startIndex: page.startIndex, totalCount: 0)
    }
    func playbackInfo(for itemID: String) async throws -> PlaybackRequest {
        let anchor = try NetworkFileLocator(
            accountID: "fixture", sourceID: "fixture", credentialRevision: CredentialRevision(),
            relativePath: "Movie/BDMV/index.bdmv",
            representation: .init(size: 40, identity: .init(kind: .strongETag, value: "\"index\""),
                                  consistency: .changeDetecting),
            formatHint: .init(container: "bdmv")
        )
        var request = PlaybackRequest(item: movie, streamURL: URL(fileURLWithPath: "/fixture/BDMV/index.bdmv"))
        request.playbackSource = .networkDisc(try NetworkDiscLocator(
            anchor: anchor, files: [.init(path: "BDMV/index.bdmv", locator: anchor)]
        ))
        return request
    }
    func reportPlayback(_ progress: PlaybackProgress, event: PlaybackEvent) async throws {}
    func imageURL(itemID: String, kind: ImageKind, maxWidth: Int?) -> URL? { nil }
}

@testable import FeatureSettings
import AppRuntime
import CoreNetworking




import Observation

private struct AtlasRoot: View {
    @State var data = AtlasModel()
    let mode = UserDefaults.standard.string(forKey:"AtlasPage") ?? "comparison"
    @ViewBuilder var body: some View {
        NavigationStack {
            switch mode {
            case "comparison": TrackerHistoryImportView(makeSession: data.makeSession)
            default: ContentUnavailableView("Fixture unavailable", systemImage: "xmark.circle")
            }
        }.preferredColorScheme(.dark).environment(\.themePalette, .dark)
    }
}




@testable import AppShell
private struct AtlasAnimeHTTP: HTTPClient {
    func send(_ endpoint:Endpoint,baseURL:URL) async throws -> (Data,HTTPURLResponse) {
        let body:String
        if endpoint.method == .post, endpoint.path.isEmpty, let raw=endpoint.body,
           let obj=try JSONSerialization.jsonObject(with:raw) as? [String:Any],
           let query=obj["query"] as? String, query.contains("Viewer"), !query.contains("mutation") {
            body = #"{"data":{"Viewer":{"id":37,"name":"Mara"},"Media":{"id":601,"idMal":701,"type":"ANIME","format":"MOVIE","mediaListEntry":null},"Page":{"pageInfo":{"currentPage":1,"perPage":50,"hasNextPage":false},"mediaList":[]}}}"#
        } else if endpoint.method == .get && endpoint.path.hasSuffix("/users/@me") { body = #"{"id":37,"name":"Mara"}"# }
        else if endpoint.method == .get && endpoint.path.hasSuffix("/animelist") { body = #"{"data":[],"paging":{}}"# }
        else if endpoint.method == .get && endpoint.path.hasSuffix("/anime/701") { body = #"{"id":701,"title":"The Last Lantern","media_type":"movie","my_list_status":null}"# }
        else { throw AppError.invalidResponse }
        return (Data(body.utf8),HTTPURLResponse(url:baseURL,statusCode:200,httpVersion:nil,headerFields:nil)!)
    }
}
@MainActor @Observable
private final class AtlasModel {
    let providers: [AtlasSourceProvider]
    let scope: WatchMutationServerScope
    let index: IdentityIndexSnapshot
    var authorized = true
    var trackerReads = 0
    var trackerWrites = 0
    var newPlay = 0
    var exported = false
    var storageFailed = false
    private let arguments = ProcessInfo.processInfo.arguments

    @ObservationIgnored private let outbox = InMemoryWatchMutationStore()
    @ObservationIgnored private var syncStore: DurableLocalStateStore?

    private func makeReconciler() -> WatchStateReconciler {
        let index = self.index
        return WatchStateReconciler(
            store: outbox,
            applier: AppShellWatchMutationApplier(
                isActive: { await self.authorized },
                validateServerScope: { try await self.requireScope($0) },
                resolveProvider: { await self.provider($0) },
                applyTrakt: { _ in try await self.unexpectedTrackerWrite() },
                applySimkl: { _ in try await self.unexpectedTrackerWrite() },
                applyAniList: { _ in try await self.unexpectedTrackerWrite() },
                applyMAL: { _ in try await self.unexpectedTrackerWrite() },
                applyWetrakr: { _, _, _, _ in try await self.unexpectedTrackerWrite() },
                applyTrackerPlayback: { _ in try await self.unexpectedTrackerWrite() },
                allAccountIDs: { await self.providers.map(\.account.id) },
                indexedSources: { identities, kind, _, _, _ in
                    index.sources(forIdentities: identities, kind: kind)
                },
                indexedAccountIDs: { index.indexedAccountIDs }
            )
        )
    }

    init() {
        var sources = [
            AtlasSourceProvider(kind: .jellyfin, id: "jellyfin", name: "Lantern House", user: "Mara"),
            AtlasSourceProvider(kind: .plex, id: "plex", name: "Northbank Cinema", user: "Theo")
        ]
        if arguments.contains("--history-ongoing-sync"), !arguments.contains("--history-servers-only") {
            sources.append(.init(kind: .mediaShare, id: "cedar", name: "Cedar Loft", user: "Mara"))
            if !arguments.contains("--history-single-share") {
                sources.append(.init(kind: .mediaShare, id: "mariner", name: "Mariner Archive", user: "Theo"))
                if arguments.contains("--history-ten-shares") {
                    for number in 3...10 {
                        sources.append(.init(kind: .mediaShare, id: "archive-\(number)", name: "Archive \(number)", user: "Mara"))
                    }
                }
            }
        }
        providers = sources
        scope = WatchMutationServerScope(
            profile: .init(id: "fixture-profile", name: "Mara"),
            accounts: providers.map(\.account)
        )
        index = IdentityIndexSnapshot(byIdentity: [
            .external(source: "tmdb", value: "550"): providers.map {
                .init(accountID: $0.account.id, itemID: "movie", providerKind: $0.kind, kind: .movie)
            }
        ])
        do { syncStore = try DurableLocalStateStore(secureStore: AtlasSourceStorage()) }
        catch { storageFailed = true }
    }

    var report: String {
        providers.map {
            "\($0.account.id)=\($0.writes),played=\($0.current.isPlayed),playback=\($0.playbackWrites),resume=\(Int($0.current.resumePosition ?? 0))"
        }.joined(separator: ";") + ";trackers=\(trackerWrites)"
            + (arguments.contains("--history-ongoing-sync")
                ? ";sync=\(sync?.isEnabled ?? false);destinations=\(sync?.grant?.scope.accounts.map(\.accountID).sorted().joined(separator: ",") ?? "");categories=\(sync?.grant?.categories.map(\.rawValue).sorted().joined(separator: ",") ?? "");storageFailed=\(storageFailed)"
                : "")
            + ";reads=\(trackerReads)"
    }

    func makeSession() -> TrackerHistoryImportSession {
        let session = makeSession(scope: scope, allowed: { true })
        return session
    }

    func makeExportSource() -> TrackerServerHistorySource {
        TrackerServerHistorySource(
            scope: scope, accounts: providers.map {
                .init(account: $0.account)
            },
            resolveProvider: {
                guard let provider = self.provider($0) else { throw TrackerHistoryError.scopeChanged }
                return provider
            },
            isAuthorized: { self.authorized }, isPlaying: { _, _ in false }
        )
    }

    func makeExportSession() throws -> TrackerHistoryExportSession<String> {
        guard let syncStore else { throw DurableLocalStateError.storageUnavailable }
        let source = makeExportSource()
        return .init(
            trackerID: "fixture", trackerName: "Fixture", connectionID: "fixture", snapshotConnectionID: "fixture",
            source: source, store: syncStore, preservesWatchDates: false,
            isConnected: { self.authorized }, supports: { $0.kind == .movie },
            readAll: { try self.exportSnapshot() },
            resolve: { _ in "550" },
            readTarget: { _ in try .init(observations: self.exportSnapshot().observations) },
            write: { _, _, _, validate in
                try await validate()
                self.trackerWrites += 1
                self.exported = true
                if self.arguments.contains("--history-lost-write-reply") {
                    throw TrackerHistoryExportError.uncertainWrite
                }
            }
        )
    }

    @MainActor
    private final class WetrakrExportFixtureHTTP: HTTPClient {
        let read: @MainActor () throws -> Bool
        let wrote: @MainActor () throws -> Void
        init(read: @escaping @MainActor () throws -> Bool, wrote: @escaping @MainActor () throws -> Void) {
            self.read = read
            self.wrote = wrote
        }

        func send(_ endpoint: Endpoint, baseURL: URL) async throws -> (Data, HTTPURLResponse) {
            try await sendRaw(endpoint, baseURL: baseURL)
        }

        func sendRaw(_ endpoint: Endpoint, baseURL: URL) async throws -> (Data, HTTPURLResponse) {
            guard endpoint.headers["Authorization"] == "Bearer fixture" else { throw AppError.unauthorized }
            let exported = try read()
            var count = 0
            let json: String
            switch (endpoint.method, endpoint.path) {
            case (.get, "/account/settings"):
                json = #"{"id":42,"info":{"username":"fixture"}}"#
            case (.get, "/sync/last_activities"):
                json = #"{"all":"2020-01-02T03:04:05.000Z"}"#
            case (.get, "/media/external/tmdb/550"):
                json = #"{"id":10,"type":"movie"}"#
            case (.get, "/movies/10"):
                json = #"{"id":10,"type":"movie","ids":{"tmdb":550},"interactions":{"user":{"tracking":{"last":{"status":"\#(exported ? "watched" : "none")"}}}}}"#
            case (.get, "/movies/10/tracking/history"):
                json = exported
                    ? #"{"data":[{"tracks":[{"_track_log_id":"play","target":"movie","status":"watched","tracked_at":"2020-01-02T03:04:05.000Z","tracked_at_unknown":true}]}],"meta":{"page":1,"limit":20,"total":1,"totalPages":1}}"#
                    : #"{"data":[],"meta":{"page":1,"limit":20,"total":0,"totalPages":0}}"#
            case (.get, "/sync/tracking/watched/history/movies"):
                count = exported ? 1 : 0
                json = exported
                    ? #"[{"id":10,"type":"movie","ids":{"tmdb":550},"play_id":"play","watched_at":"2020-01-02T03:04:05.000Z","watched_at_unknown":true}]"#
                    : "[]"
            case (.get, let path) where [
                "/sync/tracking/watched/history/episodes", "/sync/tracking/playing/movies", "/sync/tracking/playing/episodes",
                "/sync/tracking/planning/movies", "/sync/tracking/planning/shows",
                "/sync/tracking/dropped/movies", "/sync/tracking/dropped/shows", "/sync/tracking/hold/shows"
            ].contains(path):
                json = "[]"
            case (.post, "/sync/tracking"):
                guard let data = endpoint.body,
                      let body = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      body["allow_rewatch"] as? Bool == false,
                      let movies = body["movies"] as? [[String: Any]], movies.count == 1,
                      movies[0]["id"] as? Int == 10, movies[0]["status"] as? String == "watched",
                      movies[0]["tracked_at_unknown"] as? Bool == true,
                      Set(body.keys) == ["movies", "allow_rewatch"],
                      Set(movies[0].keys) == ["id", "status", "tracked_at_unknown"],
                      endpoint.headers["Idempotency-Key"]?.isEmpty == false else {
                    throw HTTPRequestNotSentError(underlying: .invalidResponse)
                }
                try wrote()
                json = #"{"added":{"plays":[{"id":10,"type":"movie","play_id":"play","watched_at":"2020-01-02T03:04:05.000Z"}]}}"#
            default:
                throw AppError.notFound
            }
            guard let response = HTTPURLResponse(
                url: baseURL, statusCode: 200, httpVersion: nil, headerFields: ["X-Pagination-Item-Count": String(count)]
            ) else { throw AppError.invalidResponse }
            return (Data(json.utf8), response)
        }
    }

    @MainActor
    private final class SimklExportFixtureHTTP: HTTPClient {
        let read: @MainActor () throws -> Bool
        let wrote: @MainActor () throws -> Void
        init(read: @escaping @MainActor () throws -> Bool, wrote: @escaping @MainActor () throws -> Void) {
            self.read = read
            self.wrote = wrote
        }

        func send(_ endpoint: Endpoint, baseURL: URL) async throws -> (Data, HTTPURLResponse) {
            try await sendRaw(endpoint, baseURL: baseURL)
        }

        func sendRaw(_ endpoint: Endpoint, baseURL: URL) async throws -> (Data, HTTPURLResponse) {
            let isPublic = ["/redirect", "/movies/10"].contains(endpoint.path)
            guard isPublic ? endpoint.headers["Authorization"] == nil
                : endpoint.headers["Authorization"] == "Bearer fixture" else { throw AppError.unauthorized }
            let exported = try read()
            var status = 200
            var headers: [String: String] = [:]
            let json: String
            switch (endpoint.method, endpoint.path) {
            case (.get, "/users/settings"):
                json = #"{"account":{"id":42},"user":{"name":"fixture"}}"#
            case (.get, "/redirect"):
                guard endpoint.redirectPolicy == .doNotFollow else { throw AppError.invalidResponse }
                status = 301
                headers["Location"] = "https://simkl.com/movies/10/fixture"
                json = ""
            case (.get, "/movies/10"):
                json = #"{"type":"movie","ids":{"simkl":10,"tmdb":550}}"#
            case (.get, "/sync/activities"):
                let stamp = exported ? "2020-01-03T00:00:00Z" : "2020-01-02T00:00:00Z"
                let fields = Dictionary(uniqueKeysWithValues: [
                    "all", "plantowatch", "watching", "completed", "hold", "dropped", "removed_from_list", "playback"
                ].map { ($0, stamp) })
                json = String(decoding: try JSONSerialization.data(withJSONObject: [
                    "all": stamp, "movies": fields, "tv_shows": fields, "anime": fields
                ]), as: UTF8.self)
            case (.get, "/sync/all-items/movies"):
                json = exported
                    ? #"{"movies":[{"status":"completed","last_watched_at":"1970-01-01T00:00:01Z","movie":{"ids":{"simkl":10,"tmdb":550}}}]}"#
                    : "{}"
            case (.get, "/sync/all-items/shows"), (.get, "/sync/all-items/anime"): json = "{}"
            case (.get, "/sync/playback"): json = "[]"
            case (.post, "/sync/history"):
                guard let data = endpoint.body,
                      let body = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      Set(body.keys) == ["movies"], let movies = body["movies"] as? [[String: Any]], movies.count == 1,
                      Set(movies[0].keys) == ["ids", "watched_at", "is_rewatch"],
                      movies[0]["ids"] as? [String: Int] == ["simkl": 10],
                      movies[0]["watched_at"] as? String == "1970-01-01T00:00:01Z",
                      movies[0]["is_rewatch"] as? Bool == false,
                      !endpoint.queryItems.contains(where: { $0.name == "allow_rewatch" }) else {
                    throw HTTPRequestNotSentError(underlying: .invalidResponse)
                }
                try wrote()
                status = 201
                json = #"{"added":{"movies":1,"shows":0,"episodes":0,"statuses":[{"request":{"type":"movie","ids":{"simkl":10},"watched_at":"1970-01-01T00:00:01Z"},"response":{"status":"completed","simkl_type":"movie"}}]},"not_found":{"movies":[],"shows":[],"episodes":[]}}"#
            default: throw AppError.notFound
            }
            guard let response = HTTPURLResponse(url: baseURL, statusCode: status, httpVersion: nil, headerFields: headers) else {
                throw AppError.invalidResponse
            }
            return (Data(json.utf8), response)
        }
    }

    @MainActor
    private final class TraktExportFixtureHTTP: HTTPClient {
        let read: @MainActor () throws -> Bool
        let wrote: @MainActor () throws -> Void
        init(read: @escaping @MainActor () throws -> Bool, wrote: @escaping @MainActor () throws -> Void) {
            self.read = read
            self.wrote = wrote
        }

        func send(_ endpoint: Endpoint, baseURL: URL) async throws -> (Data, HTTPURLResponse) {
            try await sendRaw(endpoint, baseURL: baseURL)
        }

        func sendRaw(_ endpoint: Endpoint, baseURL: URL) async throws -> (Data, HTTPURLResponse) {
            let isPublic = ["/search/tmdb/550", "/movies/10"].contains(endpoint.path)
            guard isPublic ? endpoint.headers["Authorization"] == nil
                : endpoint.headers["Authorization"] == "Bearer fixture" else { throw AppError.unauthorized }
            let exported = try read()
            let stamp = exported ? "2020-01-03T00:00:00Z" : "2020-01-02T00:00:00Z"
            let movie = #"{"ids":{"trakt":10,"tmdb":550}}"#
            var status = 200
            var headers: [String: String] = [:]
            let json: String
            switch (endpoint.method, endpoint.path) {
            case (.get, "/users/settings"):
                json = #"{"user":{"username":"fixture","ids":{"uuid":"fixture-owner"}}}"#
            case (.get, "/search/tmdb/550"): json = #"[{"type":"movie","movie":\#(movie)}]"#
            case (.get, "/movies/10"): json = movie
            case (.get, "/sync/last_activities"):
                json = #"{"all":"\#(stamp)","movies":{"watched_at":"\#(stamp)","paused_at":"\#(stamp)"},"episodes":{"watched_at":"\#(stamp)","paused_at":"\#(stamp)"},"watchlist":{"updated_at":"\#(stamp)"}}"#
            case (.get, "/users/me/history"), (.get, "/users/me/history/movies/10"):
                json = exported
                    ? #"[{"id":1,"type":"movie","action":"watch","watched_at":"2020-01-02T03:04:05.000Z","movie":\#(movie)}]"#
                    : "[]"
            case (.get, "/sync/watchlist/seasons/added/desc"), (.get, "/sync/watchlist/episodes/added/desc"),
                 (.get, "/sync/playback"), (.get, "/sync/watchlist/movies/added/desc"),
                 (.get, "/sync/watchlist/shows/added/desc"): json = "[]"
            case (.get, "/users/me/watching"): status = 204; json = ""
            case (.post, "/sync/history"):
                guard let data = endpoint.body,
                      let body = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      Set(body.keys) == ["movies"], let movies = body["movies"] as? [[String: Any]], movies.count == 1,
                      Set(movies[0].keys) == ["ids", "watched_at"],
                      movies[0]["ids"] as? [String: Int] == ["trakt": 10],
                      movies[0]["watched_at"] as? String == "2020-01-02T03:04:05.000Z" else {
                    throw HTTPRequestNotSentError(underlying: .invalidResponse)
                }
                try wrote()
                json = #"{"added":{"movies":1,"episodes":0},"updated":{"movies":0,"episodes":0},"not_found":{"movies":[],"shows":[],"seasons":[],"episodes":[]}}"#
            default: throw AppError.notFound
            }
            if endpoint.queryItems.contains(where: { $0.name == "page" }) {
                guard let count = (try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [Any])?.count else {
                    throw AppError.invalidResponse
                }
                headers = [
                    "X-Pagination-Page": "1", "X-Pagination-Limit": "100",
                    "X-Pagination-Page-Count": count == 0 ? "0" : "1", "X-Pagination-Item-Count": String(count)
                ]
            }
            guard let response = HTTPURLResponse(url: baseURL, statusCode: status, httpVersion: nil, headerFields: headers) else {
                throw AppError.invalidResponse
            }
            return (Data(json.utf8), response)
        }
    }

    private func exportSnapshot() throws -> TrackerHistorySnapshot {
        trackerReads += 1
        if trackerReads > 1, arguments.contains("--history-revoke-on-recheck") { authorized = false }
        let changed = trackerReads > 1 && arguments.contains("--history-change-on-recheck")
        let observations: [TrackerHistoryObservation]
        if changed || exported {
            observations = [try .init(
                recordID: "watch", kind: .movie, identities: [.external(source: "tmdb", value: "550")],
                fact: changed ? .resume(seconds: 50, runtime: 1_000, updatedAt: nil) : .watched(at: nil)
            )]
        } else { observations = [] }
        return try .init(trackerID: "fixture", connectionID: "fixture", observations: observations, completeness: .completeResponse)
    }

    private func makeSession(
        scope: WatchMutationServerScope, allowed: @escaping @MainActor @Sendable () -> Bool
    ) -> TrackerHistoryImportSession {
        return TrackerHistoryImportSession(
            scope: scope,
            destinations: providers.map {
                .init(account: $0.account)
            },
            reconciler: makeReconciler(),
            readSnapshot: { try self.snapshot() },
            index: { self.index },
            resolveProvider: {
                guard let provider = self.provider($0) else { throw AppError.serverUnreachable }
                return provider
            },
            isAuthorized: { self.authorized && allowed() }
        )
    }

    private func snapshot() throws -> TrackerHistorySnapshot {
        trackerReads += 1
        if trackerReads > 1, arguments.contains("--history-revoke-on-recheck") {
            authorized = false
        }
        let changed = trackerReads > 1 && arguments.contains("--history-change-on-recheck")
        return try TrackerHistorySnapshot(
            trackerID: "publicmetadb", connectionID: "fixture-connection",
            observations: [
                .init(
                    recordID: "watch-\(newPlay)", kind: .movie,
                    identities: [.external(source: "tmdb", value: "550")],
                    fact: .watched(at: Date(timeIntervalSince1970: changed ? 1_700_000_001 : 1_700_000_000))
                )
            ],
            completeness: .completeResponse
        )
    }

    private func requireScope(_ requested: WatchMutationServerScope) throws {
        guard authorized, requested.profileID == scope.profileID,
              Set(requested.accounts).isSubset(of: Set(scope.accounts)) else {
            throw WatchMutationServerScopeError.unavailable
        }
    }

    private final class AtlasSourceStorage: SecureStoring, @unchecked Sendable {
        private let lock = NSLock()
        private var values: [String: String] = [:]
        func setString(_ value: String, for key: String) throws {
            lock.lock(); defer { lock.unlock() }; values[key] = value
        }
        func string(for key: String) -> String? { lock.lock(); defer { lock.unlock() }; return values[key] }
        func readString(for key: String) throws -> String? { string(for: key) }
        func removeValue(for key: String) throws { lock.lock(); defer { lock.unlock() }; values[key] = nil }
    }

    private func provider(_ accountID: String) -> (any MediaProvider)? {
        guard authorized else { return nil }
        return providers.first { $0.account.id == accountID }
    }

    private func unexpectedTrackerWrite() throws {
        trackerWrites += 1
        throw AppError.invalidResponse
    }
}

@MainActor @Observable
private final class AtlasSourceProvider: MediaProvider, WatchStateProviding {
    let kind: ProviderKind
    let account: Account
    let session: UserSession
    var current: MediaItem
    var writes = 0
    var playbackWrites = 0
    private var reads = 0
    private let arguments = ProcessInfo.processInfo.arguments

    init(kind: ProviderKind, id: String, name: String, user: String) {
        self.kind = kind
        let server = MediaServer(
            id: id, name: name,
            baseURL: URL(string: kind == .mediaShare && id == "cedar" ? "smb://\(id).example.test/media" : "https://\(id).example.test")!, provider: kind
        )
        account = Account(
            id: id, server: server, userID: "\(id)-viewer", userName: user, deviceID: "fixture-device"
        )
        session = UserSession(
            server: server, userID: account.userID, userName: account.userName,
            deviceID: account.deviceID, accessToken: ""
        )
        current = MediaItem(
            id: "movie", title: "The Last Lantern", kind: .movie, runtime: 1_000,
            isPlayed: arguments.contains("--history-export"),
            providerIDs: ["Tmdb": "550"], sourceAccountID: account.id
        )
        if arguments.contains("--history-trakt-export") {
            current.lastPlayedAt = Date(timeIntervalSince1970: 1_577_934_245)
        }
    }

    func libraries() async throws -> [MediaLibrary] {
        arguments.contains("--history-export") ? [.init(id: "movies", title: "Movies", kind: .movie)] : []
    }
    func continueWatching(limit: Int) async throws -> [MediaItem] { [] }
    func latest(limit: Int) async throws -> [MediaItem] { [] }
    func item(id: String) async throws -> MediaItem {
        guard id == current.id else { throw AppError.notFound }
        reads += 1
        if reads > 1, arguments.contains("--history-server-change-on-recheck") {
            current.resumePosition = 50
        }
        return current
    }
    func children(of itemID: String) async throws -> [MediaItem] { throw AppError.notFound }
    func items(in containerID: String, kind: MediaItemKind, page: PageRequest) async throws -> MediaPage {
        guard arguments.contains("--history-export"), containerID == "movies", kind == .movie else {
            throw AppError.notFound
        }
        return .init(items: page.startIndex == 0 ? [current] : [], startIndex: page.startIndex, totalCount: 1)
    }
    func search(query: String, limit: Int) async throws -> [MediaItem] { [] }
    func playbackInfo(for itemID: String) async throws -> PlaybackRequest { throw AppError.notFound }
    func reportPlayback(_ progress: PlaybackProgress, event: PlaybackEvent) async throws {
        playbackWrites += 1
        throw AppError.invalidResponse
    }
    nonisolated func imageURL(itemID: String, kind: ImageKind, maxWidth: Int?) -> URL? { nil }
    func setPlayed(_ played: Bool, itemID: String) async throws {
        guard itemID == current.id else { throw AppError.notFound }
        current.isPlayed = played
        writes += 1
        if arguments.contains("--history-lost-write-reply") { throw AppError.serverUnreachable }
    }
}
