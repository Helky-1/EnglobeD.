import Foundation
import TwitchKit

public enum TwitchCustomProxyValidation: Equatable, Sendable {
    case empty
    case valid(URL)
    case invalid(Reason)

    public enum Reason: Equatable, Sendable {
        case notHTTPS
        case missingHost
        case twitchHost
        case unexpandable
    }

    /// Valide un gabarit `$channel` / `{channel}` / `[channel]` (ou base HTTPS).
    public static func validate(_ template: String, sampleChannel: String = "example") -> TwitchCustomProxyValidation {
        let trimmed = template.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        guard let url = TwitchProxyConfig.expandCustomTemplate(trimmed, channel: sampleChannel) else {
            if let raw = URL(string: trimmed.replacingOccurrences(of: "$channel", with: sampleChannel)
                .replacingOccurrences(of: "{channel}", with: sampleChannel)
                .replacingOccurrences(of: "[channel]", with: sampleChannel)) {
                if raw.scheme?.lowercased() != "https" { return .invalid(.notHTTPS) }
                if raw.host == nil || raw.host?.isEmpty == true { return .invalid(.missingHost) }
                if TwitchProxyConfig.isTwitchAdBearingPlaylistHost(raw.host) {
                    return .invalid(.twitchHost)
                }
            }
            return .invalid(.unexpandable)
        }

        if url.scheme?.lowercased() != "https" { return .invalid(.notHTTPS) }
        guard let host = url.host, !host.isEmpty else { return .invalid(.missingHost) }
        if TwitchProxyConfig.isTwitchAdBearingPlaylistHost(host) {
            return .invalid(.twitchHost)
        }
        return .valid(url)
    }

    public var isAcceptableForSave: Bool {
        switch self {
        case .empty, .valid: return true
        case .invalid: return false
        }
    }
}
