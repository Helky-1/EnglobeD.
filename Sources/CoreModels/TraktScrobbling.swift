import Foundation

/// Playback scrobble seam used by the player and watch outbox. Implementations are
/// best-effort for live UI; the durable outbox uses ``scrobbleResult`` when retries matter.
public protocol TraktScrobbling: TrackerPlaybackAdmitting {
    func scrobble(item: MediaItem, progress: Double, event: PlaybackEvent) async
    func scrobbleResult(item: MediaItem, progress: Double, event: PlaybackEvent) async throws
}

public extension TraktScrobbling {
    func scrobbleResult(item: MediaItem, progress: Double, event: PlaybackEvent) async throws {
        await scrobble(item: item, progress: progress, event: event)
    }
}

public struct DisabledTraktScrobbler: TraktScrobbling {
    public init() {}
    public func scrobble(item: MediaItem, progress: Double, event: PlaybackEvent) async {}
}

public enum TraktScrobbleError: Error, Equatable, Sendable {
    case unidentifiableItem
}

/// Lightweight identity check used by the watch outbox after TraktService was
/// removed from Englobed. Mirrors the old `TraktScrobbler.canIdentify` gate so
/// episode recovery can still pull series provider IDs when needed.
public enum TraktScrobbleIdentity {
    public static func canIdentify(_ item: MediaItem) -> Bool {
        let ids = Dictionary(uniqueKeysWithValues: item.providerIDs.map {
            ($0.key.lowercased(), $0.value)
        })
        let hasExternalID = ["imdb", "tmdb", "tvdb", "trakt"].contains { ids[$0] != nil }
        switch item.kind {
        case .movie:
            return hasExternalID
        case .episode:
            return hasExternalID && item.seasonNumber != nil && item.episodeNumber != nil
        default:
            return false
        }
    }
}