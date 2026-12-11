import Foundation

/// Journalisation injectable — no-op par défaut ; jamais de secret.
public protocol TwitchLogger: Sendable {
    func debug(_ message: @autoclosure () -> String)
    func info(_ message: @autoclosure () -> String)
    func warning(_ message: @autoclosure () -> String)
    func error(_ message: @autoclosure () -> String)
}

public struct TwitchNoopLogger: TwitchLogger {
    public init() {}
    public func debug(_ message: @autoclosure () -> String) {}
    public func info(_ message: @autoclosure () -> String) {}
    public func warning(_ message: @autoclosure () -> String) {}
    public func error(_ message: @autoclosure () -> String) {}
}

public enum TwitchLogRedactor: Sendable {
    /// Retire jetons, signatures GQL et query `sig`/`token` des URL.
    public static func redact(_ text: String) -> String {
        var output = text
        output = redactQueryParams(output, names: ["sig", "token", "access_token", "refresh_token", "client_secret"])
        // Bearer / OAuth blobs before generic header scrubbing.
        if let regex = try? NSRegularExpression(
            pattern: #"(?i)\b(Bearer|OAuth)\s+[A-Za-z0-9._\-]+"#
        ) {
            let range = NSRange(output.startIndex..<output.endIndex, in: output)
            output = regex.stringByReplacingMatches(
                in: output,
                options: [],
                range: range,
                withTemplate: "$1 <redacted>"
            )
        }
        output = redactHeaderValues(output, names: ["Authorization", "Client-ID"])
        return output
    }

    public static func redactURL(_ url: URL) -> String {
        redact(url.absoluteString)
    }

    private static func redactQueryParams(_ text: String, names: [String]) -> String {
        var output = text
        for name in names {
            guard let regex = try? NSRegularExpression(
                pattern: #"(?i)([?&]"# + NSRegularExpression.escapedPattern(for: name) + #"=)[^&\s"']+"#
            ) else { continue }
            let range = NSRange(output.startIndex..<output.endIndex, in: output)
            output = regex.stringByReplacingMatches(
                in: output,
                options: [],
                range: range,
                withTemplate: "$1<redacted>"
            )
        }
        return output
    }

    private static func redactHeaderValues(_ text: String, names: [String]) -> String {
        var output = text
        for name in names {
            guard let regex = try? NSRegularExpression(
                pattern: #"(?i)("# + NSRegularExpression.escapedPattern(for: name) + #"\s*[:=]\s*)[^\s,;]+"#
            ) else { continue }
            let range = NSRange(output.startIndex..<output.endIndex, in: output)
            output = regex.stringByReplacingMatches(
                in: output,
                options: [],
                range: range,
                withTemplate: "$1<redacted>"
            )
        }
        return output
    }
}

public enum TwitchLog {
    nonisolated(unsafe) public static var shared: any TwitchLogger = TwitchNoopLogger()

    public static func debug(_ message: @autoclosure () -> String) {
        shared.debug(TwitchLogRedactor.redact(message()))
    }

    public static func info(_ message: @autoclosure () -> String) {
        shared.info(TwitchLogRedactor.redact(message()))
    }

    public static func warning(_ message: @autoclosure () -> String) {
        shared.warning(TwitchLogRedactor.redact(message()))
    }

    public static func error(_ message: @autoclosure () -> String) {
        shared.error(TwitchLogRedactor.redact(message()))
    }
}
