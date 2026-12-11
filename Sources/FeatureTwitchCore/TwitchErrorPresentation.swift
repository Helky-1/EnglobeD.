import Foundation
import TwitchKit

public struct TwitchErrorPresentation: Equatable, Sendable {
    public enum Action: String, Equatable, Sendable, CaseIterable {
        case retry
        case useUsherDirect
        case openProxySettings
        case relink
    }

    public let title: String
    public let message: String
    public let actions: [Action]
    public let retryAfter: TimeInterval?

    public init(
        title: String,
        message: String,
        actions: [Action] = [.retry],
        retryAfter: TimeInterval? = nil
    ) {
        self.title = title
        self.message = message
        self.actions = actions
        self.retryAfter = retryAfter
    }

    public static func map(_ error: Error) -> TwitchErrorPresentation {
        let twitch = error as? TwitchError
        switch twitch {
        case .notFound:
            return TwitchErrorPresentation(
                title: "Channel offline",
                message: "This channel is offline right now.",
                actions: []
            )
        case .proxyUnavailable:
            return TwitchErrorPresentation(
                title: "Proxy unavailable",
                message: "No community playlist proxy responded. You can retry, use Usher directly (ads possible), or check proxy settings.",
                actions: [.retry, .useUsherDirect, .openProxySettings]
            )
        case .proxyPassthrough:
            return TwitchErrorPresentation(
                title: "Proxy returned Twitch CDN",
                message: "Playlist proxies only returned Twitch CDN streams (ads possible). Retry, use Usher directly, or open proxy settings.",
                actions: [.retry, .useUsherDirect, .openProxySettings]
            )
        case .rateLimited(let retryAfter):
            return TwitchErrorPresentation(
                title: "Rate limited",
                message: "Twitch rate limit reached. Try again shortly.",
                actions: [.retry],
                retryAfter: retryAfter
            )
        case .unauthorized, .expired:
            return TwitchErrorPresentation(
                title: "Session expired",
                message: "Twitch session expired. Reconnect your account.",
                actions: [.relink]
            )
        case .notConfigured:
            return TwitchErrorPresentation(
                title: "Twitch not configured",
                message: "Twitch Client ID is missing from this build.",
                actions: []
            )
        case .cancelled:
            return TwitchErrorPresentation(
                title: "Cancelled",
                message: "Playback was cancelled.",
                actions: [.retry]
            )
        case .decoding, .httpStatus, .message, .none:
            let text = twitch?.errorDescription
                ?? (error as? LocalizedError)?.errorDescription
                ?? "Something went wrong while opening this stream."
            return TwitchErrorPresentation(
                title: "Playback error",
                message: text,
                actions: [.retry]
            )
        }
    }
}
