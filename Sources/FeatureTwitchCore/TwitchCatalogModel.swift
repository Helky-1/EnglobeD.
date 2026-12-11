import Foundation
import Observation
import TwitchKit

@MainActor
@Observable
public final class TwitchCatalogModel {
    public private(set) var following: TwitchSectionLoadState<TwitchStreamCardModel> = .idle
    public private(set) var recommended: TwitchSectionLoadState<TwitchStreamCardModel> = .idle
    public private(set) var trending: TwitchSectionLoadState<TwitchStreamCardModel> = .idle
    public private(set) var categories: TwitchSectionLoadState<TwitchCategoryCardModel> = .idle
    public private(set) var isRefreshing = false
    public private(set) var lastRefreshAt: Date?
    public private(set) var needsReauthentication = false
    public var focusedStreamID: String?
    public var focusedCategoryID: String?

    public static let refreshIntervalNanoseconds: UInt64 = 75_000_000_000

    private let client: any TwitchBrowsingClient
    @ObservationIgnored private var refreshGeneration = UUID()

    public init(client: any TwitchBrowsingClient = LiveTwitchBrowsingClient()) {
        self.client = client
    }

    public var hasAnyContent: Bool {
        !following.items.isEmpty
            || !recommended.items.isEmpty
            || !trending.items.isEmpty
            || !categories.items.isEmpty
    }

    public func bootstrap() async {
        await client.bootstrap()
        needsReauthentication = await client.needsReauthentication
    }

    public func refresh(preserveSelection: Bool = true) async {
        let previousStream = focusedStreamID
        let previousCategory = focusedCategoryID
        isRefreshing = true
        defer { isRefreshing = false }

        needsReauthentication = await client.needsReauthentication
        async let followingTask: Void = loadFollowing()
        async let recommendedTask: Void = loadRecommended()
        async let trendingTask: Void = loadTrending()
        async let categoriesTask: Void = loadCategories()
        _ = await (followingTask, recommendedTask, trendingTask, categoriesTask)
        lastRefreshAt = Date()

        if preserveSelection {
            if let previousStream, streamExists(previousStream) {
                focusedStreamID = previousStream
            }
            if let previousCategory, categoryExists(previousCategory) {
                focusedCategoryID = previousCategory
            }
        }
    }

    public func runPeriodicRefreshWhileVisible() async {
        let generation = UUID()
        refreshGeneration = generation
        await refresh(preserveSelection: true)
        while !Task.isCancelled, refreshGeneration == generation {
            try? await Task.sleep(nanoseconds: Self.refreshIntervalNanoseconds)
            guard !Task.isCancelled, refreshGeneration == generation else { return }
            await refresh(preserveSelection: true)
        }
    }

    public func cancelPeriodicRefresh() {
        refreshGeneration = UUID()
    }

    private func streamExists(_ id: String) -> Bool {
        following.items.contains { $0.id == id }
            || recommended.items.contains { $0.id == id }
            || trending.items.contains { $0.id == id }
    }

    private func categoryExists(_ id: String) -> Bool {
        categories.items.contains { $0.id == id }
    }

    private func loadFollowing() async {
        following = .loading
        following = await mapStreams { try await client.followingLive(limit: 40) }
    }

    private func loadRecommended() async {
        recommended = .loading
        recommended = await mapStreams { try await client.recommendedLive(limit: 24) }
    }

    private func loadTrending() async {
        trending = .loading
        trending = await mapStreams { try await client.trending(limit: 40) }
    }

    private func loadCategories() async {
        categories = .loading
        do {
            let games = try await client.categories(limit: 40)
            categories = games.isEmpty ? .empty : .loaded(games.map(TwitchCategoryCardModel.init))
        } catch {
            categories = mapFailure(error)
        }
    }

    private func mapStreams(
        _ work: () async throws -> [TwitchStreamDTO]
    ) async -> TwitchSectionLoadState<TwitchStreamCardModel> {
        do {
            let streams = try await work()
            let cards = streams.map(TwitchStreamCardModel.init)
            return cards.isEmpty ? .empty : .loaded(cards)
        } catch {
            return mapFailure(error)
        }
    }

    private func mapFailure<Item: Equatable & Sendable>(_ error: Error) -> TwitchSectionLoadState<Item> {
        if let twitch = error as? TwitchError {
            switch twitch {
            case .unauthorized, .expired:
                needsReauthentication = true
                return .unauthorized
            case .rateLimited(let retryAfter):
                return .rateLimited(retryAfter: retryAfter)
            default:
                break
            }
        }
        if (error as NSError).domain == NSURLErrorDomain {
            return .offline
        }
        let message = (error as? LocalizedError)?.errorDescription ?? "Couldn't load this section."
        return .failed(message)
    }
}
