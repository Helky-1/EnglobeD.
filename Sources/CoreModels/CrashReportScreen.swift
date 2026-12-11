import Foundation

/// Fixed screen categories used for local navigation / stall diagnostics.
/// Formerly tagged onto Sentry crash reports; Englobed has no crash endpoint.
public enum CrashReportScreen: String, Sendable {
    case startup, home, library, allLibraries, detail, settings, watchlist, search
    case music, liveTV, downloads, playback, profiles, unknown

    public init(context: String) {
        switch context {
        case "startup": self = .startup
        case "home": self = .home
        case "library": self = .library
        case "allLibraries": self = .allLibraries
        case "detail": self = .detail
        case "settings": self = .settings
        case "watchlist": self = .watchlist
        case "search": self = .search
        case "music": self = .music
        case "liveTV": self = .liveTV
        case "downloads": self = .downloads
        case "playback": self = .playback
        case "profiles": self = .profiles
        default: self = context.hasPrefix("library:") ? .library : .unknown
        }
    }
}
