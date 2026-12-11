import Foundation

/// Décide si un jeton OAuth Twitch peut être joint à une requête.
/// Jamais vers proxys community ni CDN tiers — uniquement `*.twitch.tv` / `*.ttvnw.net`.
public enum TwitchOAuthHeaderPolicy: Sendable {
    public static func shouldAttachAuthorization(to url: URL) -> Bool {
        isTwitchFirstPartyHost(url.host)
    }

    public static func isTwitchFirstPartyHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased(), !host.isEmpty else { return false }
        if host == "ttvnw.net" || host.hasSuffix(".ttvnw.net") { return true }
        if host == "twitch.tv" || host.hasSuffix(".twitch.tv") { return true }
        return false
    }

    /// Headers `Authorization: OAuth …` uniquement si l’hôte est first-party Twitch.
    public static func oauthAuthorizationHeaders(
        token: String?,
        for url: URL
    ) -> [String: String] {
        guard shouldAttachAuthorization(to: url),
              let token,
              !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return [:] }
        return ["Authorization": "OAuth \(token)"]
    }

    /// Fusionne des headers de base avec un éventuel Authorization OAuth filtré.
    public static func mergingPlaybackHeaders(
        _ base: [String: String],
        oauthToken: String?,
        for url: URL
    ) -> [String: String] {
        var headers = base
        headers.removeValue(forKey: "Authorization")
        for (key, value) in oauthAuthorizationHeaders(token: oauthToken, for: url) {
            headers[key] = value
        }
        return headers
    }
}
