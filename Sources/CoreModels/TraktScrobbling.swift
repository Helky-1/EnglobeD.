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