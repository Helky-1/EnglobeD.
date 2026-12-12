import Foundation
import Observation
import CoreModels

/// First-class Englobed search buckets shown as independent sections.
public enum EnglobedSearchBucket: String, Hashable, Sendable, CaseIterable, Identifiable {
    case stremio
    case liveTV
    case twitch

    public var id: String { rawValue }

    public var title: LocalizedStringResource {
        switch self {
        case .stremio:
            return LocalizedStringResource(
                "search.bucket.stremio",
                defaultValue: "Stremio",
                comment: "Global search section for Stremio movies and series."
            )
        case .liveTV:
            return LocalizedStringResource(
                "search.bucket.liveTV",
                defaultValue: "Live TV",
                comment: "Global search section for IPTV channel names."
            )
        case .twitch:
            return LocalizedStringResource(
                "search.bucket.twitch",
                defaultValue: "Twitch",
                comment: "Global search section for Twitch channels and streams."
            )
        }
    }
}

public struct EnglobedChannelSearchHit: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let number: String?
    public let logoURL: URL?

    public init(id: String, name: String, number: String? = nil, logoURL: URL? = nil) {
        self.id = id
        self.name = name
        self.number = number
        self.logoURL = logoURL
    }
}

public struct EnglobedTwitchSearchHit: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String  // l10n:content — Twitch channel/stream title from the provider
    public let subtitle: String?  // l10n:content — Twitch provider subtitle (game/category)
    public let artworkURL: URL?
    public let isLive: Bool

    public init(
        id: String,
        title: String,  // l10n:content — Twitch channel/stream title from the provider
        subtitle: String? = nil,  // l10n:content — Twitch provider subtitle (game/category)
        artworkURL: URL? = nil,
        isLive: Bool = true
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.artworkURL = artworkURL
        self.isLive = isLive
    }
}

public enum EnglobedSearchSectionPhase: Equatable, Sendable {
    case idle
    case loading
    case loaded
    case empty
    case failed(String)
}

public struct EnglobedSearchSectionState: Equatable, Sendable, Identifiable {
    public var id: EnglobedSearchBucket { bucket }
    public let bucket: EnglobedSearchBucket
    public var phase: EnglobedSearchSectionPhase
    public var mediaItems: [MediaItem]
    public var channels: [EnglobedChannelSearchHit]
    public var twitchHits: [EnglobedTwitchSearchHit]

    public init(
        bucket: EnglobedSearchBucket,
        phase: EnglobedSearchSectionPhase = .idle,
        mediaItems: [MediaItem] = [],
        channels: [EnglobedChannelSearchHit] = [],
        twitchHits: [EnglobedTwitchSearchHit] = []
    ) {
        self.bucket = bucket
        self.phase = phase
        self.mediaItems = mediaItems
        self.channels = channels
        self.twitchHits = twitchHits
    }

    public var isEmpty: Bool {
        mediaItems.isEmpty && channels.isEmpty && twitchHits.isEmpty
    }

    public var hasContent: Bool { !isEmpty }
}

/// Indexes IPTV channel **names** only — never a full EPG scan in the UI path.
public protocol EnglobedChannelNameIndexing: Sendable {
    func channelsMatching(query: String, limit: Int) async -> [EnglobedChannelSearchHit]
}

public protocol EnglobedTwitchSearching: Sendable {
    func search(query: String, limit: Int) async throws -> [EnglobedTwitchSearchHit]
}

public protocol EnglobedStremioSearching: Sendable {
    func search(query: String, limit: Int) async throws -> [MediaItem]
}

/// In-memory name index: filter on a pre-built list (windowed, never loads EPG).
public struct EnglobedStaticChannelNameIndex: EnglobedChannelNameIndexing {
    private let channels: [EnglobedChannelSearchHit]

    public init(channels: [EnglobedChannelSearchHit]) {
        self.channels = channels
    }

    public func channelsMatching(query: String, limit: Int) async -> [EnglobedChannelSearchHit] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty, limit > 0 else { return [] }
        var hits: [EnglobedChannelSearchHit] = []
        hits.reserveCapacity(min(limit, channels.count))
        for channel in channels {
            if Task.isCancelled { break }
            if channel.name.lowercased().contains(needle) {
                hits.append(channel)
                if hits.count >= limit { break }
            }
        }
        return hits
    }
}

/// Aggregates Stremio / Live TV / Twitch with independent failure domains,
/// 300 ms debounce, and cancellation on query change (pair with `.task(id:)`).
@MainActor
@Observable
public final class EnglobedGlobalSearchModel {
    public var query: String = ""
    public private(set) var sections: [EnglobedSearchSectionState]
    public private(set) var generation = 0

    private let stremio: (any EnglobedStremioSearching)?
    private let channels: (any EnglobedChannelNameIndexing)?
    private let twitch: (any EnglobedTwitchSearching)?
    private let debounce: Duration
    private let limit: Int

    public init(
        stremio: (any EnglobedStremioSearching)? = nil,
        channels: (any EnglobedChannelNameIndexing)? = nil,
        twitch: (any EnglobedTwitchSearching)? = nil,
        debounceMilliseconds: Int = 300,
        limit: Int = 40
    ) {
        self.stremio = stremio
        self.channels = channels
        self.twitch = twitch
        self.debounce = .milliseconds(debounceMilliseconds)
        self.limit = limit
        self.sections = EnglobedSearchBucket.allCases.map {
            EnglobedSearchSectionState(bucket: $0)
        }
    }

    public var firstNonEmptyBucket: EnglobedSearchBucket? {
        sections.first(where: \.hasContent)?.bucket
    }

    public var allEmpty: Bool {
        sections.allSatisfy { $0.phase == .empty || ($0.phase == .loaded && $0.isEmpty) }
    }

    public var hasPartialFailure: Bool {
        sections.contains {
            if case .failed = $0.phase { return true }
            return false
        }
    }

    public func search() async {
        generation += 1
        let current = generation
        let requested = SearchPolicy.normalized(query)

        guard SearchPolicy.shouldSearch(requested) else {
            sections = EnglobedSearchBucket.allCases.map {
                EnglobedSearchSectionState(bucket: $0, phase: .idle)
            }
            return
        }

        sections = EnglobedSearchBucket.allCases.map {
            EnglobedSearchSectionState(bucket: $0, phase: .loading)
        }

        try? await Task.sleep(for: debounce)
        guard !Task.isCancelled, generation == current,
              SearchPolicy.isCurrent(requestedQuery: requested, liveQuery: query)
        else { return }

        await withTaskGroup(of: (EnglobedSearchBucket, EnglobedSearchSectionState).self) { group in
            group.addTask { await self.runStremio(query: requested, generation: current) }
            group.addTask { await self.runLiveTV(query: requested, generation: current) }
            group.addTask { await self.runTwitch(query: requested, generation: current) }

            for await (bucket, state) in group {
                guard !Task.isCancelled, self.generation == current else { return }
                if let index = self.sections.firstIndex(where: { $0.bucket == bucket }) {
                    self.sections[index] = state
                }
            }
        }
    }

    private func runStremio(query: String, generation: Int) async -> (EnglobedSearchBucket, EnglobedSearchSectionState) {
        guard let stremio else {
            return (.stremio, .init(bucket: .stremio, phase: .empty))
        }
        do {
            let items = try await stremio.search(query: query, limit: limit)
            guard self.generation == generation else {
                return (.stremio, .init(bucket: .stremio, phase: .loading))
            }
            let moviesSeries = items.filter { $0.kind == .movie || $0.kind == .series }
            if moviesSeries.isEmpty {
                return (.stremio, .init(bucket: .stremio, phase: .empty))
            }
            return (.stremio, .init(bucket: .stremio, phase: .loaded, mediaItems: moviesSeries))
        } catch is CancellationError {
            return (.stremio, .init(bucket: .stremio, phase: .loading))
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "Stremio search failed."
            return (.stremio, .init(bucket: .stremio, phase: .failed(message)))
        }
    }

    private func runLiveTV(query: String, generation: Int) async -> (EnglobedSearchBucket, EnglobedSearchSectionState) {
        guard let channels else {
            return (.liveTV, .init(bucket: .liveTV, phase: .empty))
        }
        let hits = await channels.channelsMatching(query: query, limit: limit)
        guard self.generation == generation else {
            return (.liveTV, .init(bucket: .liveTV, phase: .loading))
        }
        if hits.isEmpty {
            return (.liveTV, .init(bucket: .liveTV, phase: .empty))
        }
        return (.liveTV, .init(bucket: .liveTV, phase: .loaded, channels: hits))
    }

    private func runTwitch(query: String, generation: Int) async -> (EnglobedSearchBucket, EnglobedSearchSectionState) {
        guard let twitch else {
            return (.twitch, .init(bucket: .twitch, phase: .empty))
        }
        do {
            let hits = try await twitch.search(query: query, limit: limit)
            guard self.generation == generation else {
                return (.twitch, .init(bucket: .twitch, phase: .loading))
            }
            if hits.isEmpty {
                return (.twitch, .init(bucket: .twitch, phase: .empty))
            }
            return (.twitch, .init(bucket: .twitch, phase: .loaded, twitchHits: hits))
        } catch is CancellationError {
            return (.twitch, .init(bucket: .twitch, phase: .loading))
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "Twitch search failed."
            return (.twitch, .init(bucket: .twitch, phase: .failed(message)))
        }
    }
}
