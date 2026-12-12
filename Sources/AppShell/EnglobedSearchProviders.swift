import CoreModels
import FeatureSearchCore
import FeatureTwitchCore

/// Stremio / media-account search used by the global Englobed search tab.
struct EnglobedAccountStremioSearch: EnglobedStremioSearching {
    let accounts: [ResolvedAccount]
    let limitDefault: Int

    init(accounts: [ResolvedAccount], limitDefault: Int = 40) {
        self.accounts = accounts
        self.limitDefault = limitDefault
    }

    func search(query: String, limit: Int) async throws -> [MediaItem] {
        let capped = max(1, min(limit, limitDefault))
        guard !accounts.isEmpty else { return [] }
        var collected: [MediaItem] = []
        var lastError: Error?
        for account in accounts {
            do {
                let items = try await account.provider.search(query: query, limit: capped)
                collected.append(contentsOf: items.map { $0.taggingSource(account.account.id) })
                if collected.count >= capped { break }
            } catch {
                lastError = error
            }
        }
        if collected.isEmpty, let lastError {
            throw lastError
        }
        return Array(collected.prefix(capped))
    }
}

/// Twitch Helix search adapter for the global search tab.
struct EnglobedTwitchSearchAdapter: EnglobedTwitchSearching {
    let client: any TwitchBrowsingClient

    func search(query: String, limit: Int) async throws -> [EnglobedTwitchSearchHit] {
        let streams = try await client.search(query: query, limit: limit, liveOnly: false)
        return streams.map {
            let card = TwitchStreamCardModel(stream: $0)
            return EnglobedTwitchSearchHit(
                id: card.id,
                title: card.displayName,
                subtitle: card.title,
                artworkURL: card.thumbnailURL(),
                isLive: card.isLive
            )
        }
    }
}
