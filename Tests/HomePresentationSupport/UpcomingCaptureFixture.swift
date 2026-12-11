import AppRuntime
import CoreModels
import CoreUI
@testable import FeatureHomeCore
import FeatureAuth
import MetadataKit
import SwiftUI
import UIKit
import Vision
@testable import AppShell
import FeatureHome

struct UpcomingCaptureFixture: View {
    @State private var fixture = UpcomingCaptureState()
    @State private var isLoaded = false
    @State private var navigationChrome = NavigationChromeModel()
    @State private var tvSelection: NavigationRailDestination =
        ProcessInfo.processInfo.arguments.contains("--capture-home") ? .home : .upcoming
    private let palette = ThemePalette.dark

    var body: some View {
        Group {
            if ProcessInfo.processInfo.arguments.contains("--capture-pinned") {
                NavigationRailShell(
                    profile: Profile(name: "Viewer"), entries: [],
                    destinations: [.home, .upcoming], selection: $tvSelection,
                    onOpenProfileSwitcher: {}, chrome: navigationChrome,
                    content: page(home: tvSelection == .home), contentDestination: tvSelection
                )
                .environment(navigationChrome)
                .environment(\.plozzNavigationStyle, .rail)
            } else {
                TopBarNavigation(
                    destinations: [.home, .upcoming, .watchlist, .search],
                    selection: $tvSelection, preventsAccidentalExit: true,
                    content: { destination, _ in
                        AnyView(page(home: destination == .home))
                    },
                    label: { destination in
                        switch destination {
                        case .home: AnyView(Label("Home", systemImage: "house"))
                        case .upcoming: AnyView(Label("Upcoming", systemImage: "calendar"))
                        case .watchlist: AnyView(Label("Watchlist", systemImage: "bookmark"))
                        default: AnyView(Label("Search", systemImage: "magnifyingglass"))
                        }
                    },
                    profile: Profile(name: "Viewer"), onOpenProfileSwitcher: {}
                )
            }
        }
        .environment(\.themePalette, palette)
        .environment(\.plozzCardStyle, .borderless)
        .preferredColorScheme(.dark)
        .tint(palette.primaryText)
        .environment(\.plozzReduceTransparency, ProcessInfo.processInfo.arguments.contains("--capture-opaque"))
        .task {
            await fixture.load()
            isLoaded = true
        }
    }


    private func page(home: Bool) -> some View {
        NavigationStack {
            Group {
                if home {
                    if ProcessInfo.processInfo.arguments.contains("--capture-sparse") {
                        Button("Home fixture") {}.navigationEntryFocus(.content)
                    } else {
                        homeContent
                    }
                } else {
                    UpcomingView(
                        model: fixture.home.upcoming,
                        interval: DateInterval(
                            start: Date().addingTimeInterval(-30 * 86_400),
                            end: Date().addingTimeInterval(90 * 86_400)
                        )
                    )
                }
            }
            .background { AppBackground(palette: palette) }
        }
    }

    @ViewBuilder
    private var homeContent: some View {
        HomeView(
            viewModel: fixture.home, visibility: fixture.visibility,
            heroSettings: fixture.hero,
            heroBackground: fixture.background,
            heroTrailerController: fixture.trailer,
            heroIsFrontmost: true, heroRuntime: fixture.heroRuntime,
            navigationStyle: .tabBar,
            onSelectItem: { _ in }, onPlayItem: { _ in },
            onSelectLibrary: { _ in }, onBrowse: { destination in
                if case .upcoming = destination { tvSelection = .upcoming }
            }
        )
    }
}

@MainActor
final class UpcomingCaptureState {
    let home: HomeViewModel
    let releases: [UpcomingRelease]
    fileprivate let phases: UpcomingCapturePhases
    let visibility: HomeLibraryVisibilityModel
    let hero = HeroSettingsModel(store: InMemoryHeroSettingsStore())
    let background = HeroBackgroundSettingsModel(store: InMemoryHeroBackgroundSettingsStore())
    let trailer = HeroTrailerController()
    let heroRuntime = HomeHeroRuntimeState()

    init(releases: [UpcomingRelease]? = nil) {
        let phases = UpcomingCapturePhases()
        self.phases = phases
        let releases = releases ?? UpcomingCaptureProvider.releases
        self.releases = releases
        let provider = UpcomingCaptureProvider()
        let account = Account(id: "upcoming-capture", from: provider.session)
        let defaults = UserDefaults(suiteName: "UpcomingCapture.\(UUID().uuidString)")!
        visibility = HomeLibraryVisibilityModel(store: HomeLibraryVisibilityStore(defaults: defaults))
        hero.settings.isEnabled = false
        hero.settings.style = .carousel
        visibility.useRowDefaults(.combined)
        visibility.setContinueWatchingLayout(.landscape)
        let rows: [HomeRowID] = [.global(.continueWatching), .global(.upcoming), .global(.recentlyAdded)]
        visibility.applyRows(
            .init(enabled: rows, disabled: HomeRowChoice.shared.map(\.id).filter { !rows.contains($0) }),
            choices: HomeRowChoice.shared
        )
        let visibility = visibility
        home = HomeViewModel(
            accounts: [.init(account: account, provider: provider)],
            profileNamespace: "upcoming-capture",
            layoutStore: InMemoryHomeLayoutStore(), contentStore: InMemoryHomeContentStore(),
            currentVisibility: { visibility.visibility }
        )
    }

    func load() async {
        await home.load()
        if ProcessInfo.processInfo.arguments.contains("--capture-progressive") { return }
        let scope = "upcoming-capture"
        let namespace: String? = "upcoming-capture"
        let releases = releases
        await home.upcoming.refresh(scope: scope, namespace: namespace, isCurrent: { true }) {
            UpcomingFeedSnapshot(releases: releases)
        }
    }
}

private actor UpcomingCapturePhases {
    private var phase = 0

    func advance(to phase: Int) { self.phase = phase }

    func wait(for phase: Int) async throws {
        for _ in 0..<400 {
            if self.phase >= phase { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        preconditionFailure("Upcoming capture did not advance its loading phase")
    }
}

private struct UpcomingCaptureProvider: MediaProvider {
    let kind: ProviderKind = .jellyfin
    var session: UserSession {
        .init(
            server: .init(
                id: "upcoming-capture", name: "Preview",
                baseURL: URL(string: "https://upcoming-preview.example.invalid")!, provider: .jellyfin
            ),
            userID: "preview", userName: "Preview", deviceID: "fixture", accessToken: "fixture"
        )
    }

    static let series: [MediaItem] = [
        ("The Simpsons", "637/1594614", "218/547446"),
        ("Severance", "548/1371406", "384/960581"),
        ("Silo", "631/1577677", "459/1149869"),
        ("Slow Horses", "641/1604425", "471/1178812"),
        ("Foundation", "573/1433544", "262/656371")
    ].enumerated().map { index, example in
        var item = MediaItem(
            id: "capture-show-\(index)", title: example.0, kind: .series,
            allowsTitleBasedMetadataMatching: false
        )
        item.sourceAccountID = "upcoming-capture"
        item.libraryID = "shows"
        item.overview = "Upcoming detail for \(example.0)."
        item.posterURL = URL(string: "https://static.tvmaze.com/uploads/images/original_untouched/\(example.1).jpg")
        item.backdropURL = URL(string: "https://static.tvmaze.com/uploads/images/original_untouched/\(example.2).jpg")
        return item
    }

    func libraries() async throws -> [MediaLibrary] {
        [.init(id: "shows", title: "Shows", kind: .series)]
    }
    func continueWatching(limit: Int) async throws -> [MediaItem] {
        Array(Self.series.suffix(3).enumerated().map { index, series in
            var episode = series
            episode.id = "continue-\(series.id)"
            episode.kind = .episode
            episode.seriesID = series.id
            episode.seriesPosterURL = series.posterURL
            episode.fallbackArtworkURL = series.backdropURL
            episode.parentTitle = series.title
            episode.seasonNumber = 1
            episode.episodeNumber = index + 3
            episode.resumePosition = TimeInterval((index + 1) * 400)
            episode.runtime = 3_000
            return episode
        }.prefix(limit))
    }
    func latest(limit: Int) async throws -> [MediaItem] { Array(Self.series.reversed().prefix(limit)) }
    func items(in containerID: String, kind: MediaItemKind, page: PageRequest) async throws -> MediaPage {
        .init(
            items: Array(Self.series.dropFirst(page.startIndex).prefix(page.limit)),
            startIndex: page.startIndex, totalCount: Self.series.count
        )
    }
    func item(id: String) async throws -> MediaItem {
        guard let item = Self.series.first(where: { $0.id == id }) else { throw AppError.notFound }
        return item
    }
    func children(of itemID: String) async throws -> [MediaItem] { [] }
    func search(query: String, limit: Int) async throws -> [MediaItem] { [] }
    func playbackInfo(for itemID: String) async throws -> PlaybackRequest { throw AppError.notFound }
    func reportPlayback(_ progress: PlaybackProgress, event: PlaybackEvent) async throws {}
    func imageURL(itemID: String, kind: ImageKind, maxWidth: Int?) -> URL? { nil }

    static var releases: [UpcomingRelease] {
        let today = Calendar.current.startOfDay(for: Date())
        if ProcessInfo.processInfo.arguments.contains("--capture-sparse") {
            return [("first", "First upcoming movie", 2), ("later", "Later upcoming movie", 10)].flatMap { id, title, offset in
                UpcomingReleaseBuilder.movies(
                    [.init(kind: .digital, date: Calendar.current.date(byAdding: .day, value: offset, to: today)!,
                           regionCode: "US")],
                    for: MediaItem(id: id, title: title, kind: .movie), interests: [.watchlist], regionCode: "US"
                )
            }
        }
        let dense = ProcessInfo.processInfo.arguments.contains("--capture-dense")
        let thirty = ProcessInfo.processInfo.arguments.contains("--capture-thirty")
        let items = thirty ? (0..<30).map { index in
            var item = Self.series[index % Self.series.count]
            let number = String(format: "%02d", index + 1)
            item.id = "capture-busy-show-\(number)"
            item.title = "\(number). \(item.title)"
            return item
        } : Array(Self.series.prefix(dense ? Self.series.count : 3))
        var result = items.enumerated().flatMap { index, item -> [UpcomingRelease] in
            let day = Calendar.current.date(byAdding: .day, value: thirty || dense || index == 0 ? 0 : 1, to: today)!
            let episodes = (0..<(index == 1 ? 3 : 1)).map { offset in
                UpcomingEpisode(
                    seriesIdentity: .external(source: "capture", value: "\(index)"),
                    seasonNumber: index == 0 ? 38 : 3, episodeNumber: (index == 0 ? 6 : 1) + offset,
                    title: nil, airDate: day, datePrecision: .dateOnly,
                    source: .tvmaze, sourceURL: nil, refreshedAt: today
                )
            }
            return UpcomingReleaseBuilder.episodes(episodes, for: item)
        }
        let movie = MediaItem(id: "capture-movie", title: "A saved movie", kind: .movie)
        result += UpcomingReleaseBuilder.movies(
            [.init(kind: .digital, date: Calendar.current.date(byAdding: .day, value: 2, to: today)!, regionCode: "US")],
            for: movie, interests: [.watchlist], regionCode: "US"
        )
        let manyDays = ProcessInfo.processInfo.arguments.contains("--capture-many-days")
        if manyDays || (!thirty && ["--capture-scrolled", "--capture-selection", "--capture-calendar-collapsed", "--capture-calendar-resize"]
            .contains(where: ProcessInfo.processInfo.arguments.contains)) {
            for index in 3..<20 {
                var item = series[index % series.count]
                if manyDays {
                    item.id = "capture-calendar-day-\(index)"
                    item.title = "Upcoming day \(index)"
                }
                result += UpcomingReleaseBuilder.episodes(
                    [.init(
                        seriesIdentity: .external(source: "capture", value: item.id),
                        seasonNumber: 1, episodeNumber: index,
                        title: nil, airDate: Calendar.current.date(byAdding: .day, value: index, to: today)!,
                        datePrecision: .dateOnly,
                        source: .tvmaze, sourceURL: nil, refreshedAt: today
                    )],
                    for: item
                )
            }
        }
        if ProcessInfo.processInfo.arguments.contains("--capture-progressive")
            || ProcessInfo.processInfo.arguments.contains("--capture-elasticity") {
            let future = result
            let offsets = ProcessInfo.processInfo.arguments.contains("--capture-elasticity")
                ? [-30, -20, -10, -2, 3, 5, 10, 20] : [-30, -20, -10, -2]
            for offset in offsets {
                let date = Calendar.current.date(byAdding: .day, value: offset, to: today)!
                result += future.prefix(3).map { release in
                    UpcomingRelease(
                        id: "\(release.id)-past-\(offset)", titleKey: release.titleKey, item: release.item,
                        date: date, datePrecision: release.datePrecision, kind: release.kind,
                        interests: release.interests, episodes: release.episodes
                    )
                }
            }
        }
        return UpcomingReleaseBuilder.merging(result)
    }
}
