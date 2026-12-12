import Foundation
#if canImport(OSLog)
import OSLog
#endif

/// Instruments signposts for Englobed launch / detail / playback budgets.
/// Read in Instruments → os_signpost / Points of Interest
/// (subsystem `com.englobed.tv`, category `performance`).
/// See docs/performance-debugging.md.
public enum EnglobedSignposts {
    public static let subsystem = "com.englobed.tv"

    #if canImport(OSLog)
    private static let log = OSLog(subsystem: subsystem, category: "performance")
    #endif

    public enum Interval: String, Sendable {
        case launchToFirstFrame = "launch.to_first_frame"
        case openDetail = "navigation.open_detail"
        case startPlaybackStremio = "playback.start.stremio"
        case startPlaybackTwitch = "playback.start.twitch"
    }

    public struct Token: Sendable {
        fileprivate let interval: Interval
        fileprivate let id: OSSignpostID
    }

    public static func begin(_ interval: Interval) -> Token {
        #if canImport(OSLog)
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: "Englobed", signpostID: id, "%{public}s", interval.rawValue)
        return Token(interval: interval, id: id)
        #else
        return Token(interval: interval, id: .invalid)
        #endif
    }

    public static func end(_ token: Token) {
        #if canImport(OSLog)
        os_signpost(
            .end, log: log, name: "Englobed", signpostID: token.id,
            "%{public}s", token.interval.rawValue
        )
        #endif
    }
}
