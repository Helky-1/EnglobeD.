import Foundation

/// Proxies playlist HLS community (pas Usher Twitch).
/// Query params alignés sur XtraATV / luminous (`fast_bread`, codecs Enhanced Broadcasting).
public enum TwitchProxyConfig {
    public static let lastValidProxyHostKey = "com.englobed.twitch.lastValidProxyHost"
    public static let customPlaylistProxyURLKey = "customPlaylistProxyURL"

    /// Codecs demandés pour exposer le 1440p (HEVC / AV1) quand le proxy le fournit.
    public static let supportedCodecsQueryValue = "av1,h265,h264"

    /// Bases playlist community — copie exacte de la référence Helky-1/Englobed.
    /// Éditer uniquement ce tableau. Dernière vérification : 2026-12-11.
    public static let livePlaylistBases: [String] = [
        "https://eu.luminous.dev/live",
        "https://eu2.luminous.dev/live",
        "https://eu3.luminous.dev/live",
        "https://as.luminous.dev/live",
        "https://twitch-al.nadeko.net/live",
        "https://lb-eu.cdn-perfprod.com/live",
        "https://lb-eu2.cdn-perfprod.com/live",
        "https://lb-eu3.cdn-perfprod.com/live",
        "https://lb-eu4.cdn-perfprod.com/live",
        "https://lb-eu5.cdn-perfprod.com/live",
        "https://lb-na.cdn-perfprod.com/live",
        "https://lb-as.cdn-perfprod.com/live",
        "https://lb-sa.cdn-perfprod.com/live",
    ]

    /// Store injecté (tests : `MemoryKeyValueStore`). Pas de `UserDefaults` direct ici.
    public static var store: any KeyValueStoring {
        get { StoreBox.shared.get() }
        set { StoreBox.shared.set(newValue) }
    }

    /// Santé des hôtes (TTL 10 min).
    public static let health: ProxyHealth = .shared

    private final class StoreBox: @unchecked Sendable {
        static let shared = StoreBox()
        private let lock = NSLock()
        private var value: any KeyValueStoring = UserDefaultsKeyValueStore()
        func get() -> any KeyValueStoring {
            lock.lock(); defer { lock.unlock() }
            return value
        }
        func set(_ newValue: any KeyValueStoring) {
            lock.lock(); defer { lock.unlock() }
            value = newValue
        }
    }

    public static func livePlaylistURL(base: String, channel: String) -> URL? {
        let login = channel.lowercased()
        var comps = URLComponents(string: "\(base)/\(login)")
        comps?.queryItems = playlistQueryItems(existing: nil)
        guard let url = comps?.url, isAllowedPlaylistMasterURL(url) else { return nil }
        return url
    }

    public static func expandCustomTemplate(_ template: String, channel: String) -> URL? {
        let login = channel.lowercased()
        let trimmed = template.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let hasPlaceholder =
            trimmed.contains("$channel")
            || trimmed.contains("{channel}")
            || trimmed.contains("[channel]")
        let rawURL: URL?
        if hasPlaceholder {
            let expanded = trimmed
                .replacingOccurrences(of: "$channel", with: login)
                .replacingOccurrences(of: "{channel}", with: login)
                .replacingOccurrences(of: "[channel]", with: login)
            rawURL = URL(string: expanded)
        } else {
            let base = trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            rawURL = livePlaylistURL(base: base, channel: login)
        }
        guard let rawURL, let enriched = ensuringPlaylistQueryItems(rawURL),
              isAllowedPlaylistMasterURL(enriched)
        else { return nil }
        return enriched
    }

    public static func builtinCandidateURLs(
        for channel: String,
        store: (any KeyValueStoring)? = nil,
        health: ProxyHealth? = nil
    ) async -> [URL] {
        let store = store ?? Self.store
        let health = health ?? Self.health
        var urls: [URL] = []
        for base in livePlaylistBases {
            guard let url = livePlaylistURL(base: base, channel: channel) else { continue }
            if await health.isFailed(url.host) { continue }
            urls.append(url)
        }
        guard let lastHost = store.string(forKey: lastValidProxyHostKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
            !lastHost.isEmpty
        else { return urls }
        let preferred = urls.filter { ($0.host ?? "").lowercased() == lastHost }
        let rest = urls.filter { ($0.host ?? "").lowercased() != lastHost }
        return preferred + rest
    }

    public static func rememberValidProxyHost(
        from url: URL,
        maxVideoHeight: Int? = nil,
        latencySeconds: TimeInterval? = nil,
        store: (any KeyValueStoring)? = nil,
        health: ProxyHealth? = nil
    ) async {
        guard let host = url.host?.lowercased(), !host.isEmpty else { return }
        let health = health ?? Self.health
        let store = store ?? Self.store
        await health.rememberSuccess(
            host: host,
            maxVideoHeight: maxVideoHeight,
            latencySeconds: latencySeconds
        )
        store.set(host, forKey: lastValidProxyHostKey)
    }

    public static func markFailedProxyHost(_ host: String?) async {
        await health.markFailed(host)
    }

    public static func clearFailedProxyHost(_ host: String?) async {
        await health.clearFailed(host)
    }

    public static func isFailedProxyHost(_ host: String?) async -> Bool {
        await health.isFailed(host)
    }

    /// Remet la santé proxy (UI / tests).
    public static func resetProxyHealth() async {
        await health.reset()
    }

    /// Compat tests synchrones (réinitialise santé + sticky host en mémoire store).
    public static func resetFailedProxyHostsForTests() async {
        await health.reset()
    }

    public static func isAllowedPlaylistMasterURL(_ url: URL) -> Bool {
        isCommunityPlaylistProxyHost(url.host)
    }

    public static func isCommunityPlaylistProxyHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased(), !host.isEmpty else { return false }
        return !isTwitchAdBearingPlaylistHost(host)
    }

    public static func isTwitchAdBearingPlaylistHost(_ host: String?) -> Bool {
        guard let host = host?.lowercased(), !host.isEmpty else { return false }
        if host == "usher.ttvnw.net" || host.hasSuffix(".ttvnw.net") || host == "ttvnw.net" {
            return true
        }
        if host == "twitch.tv" || host.hasSuffix(".twitch.tv") {
            return true
        }
        return false
    }

    /// Master « proxy » dont les variantes pointent encore vers le CDN Twitch (pubs stitchées possibles).
    public static func masterPassesThroughTwitchCDN(body: String, masterURL: URL) -> Bool {
        TwitchHLSMasterParser.parse(body: body, masterURL: masterURL)
            .contains { isTwitchAdBearingPlaylistHost($0.playlistURL?.host) }
    }

    /// Query items playlist (XtraATV `addQueryParams`) — ajout seulement s’ils sont absents.
    public static func playlistQueryItems(existing: [URLQueryItem]?) -> [URLQueryItem] {
        var items = existing ?? []
        func set(_ name: String, _ value: String) {
            if items.contains(where: { $0.name == name }) { return }
            items.append(URLQueryItem(name: name, value: value))
        }
        set("allow_source", "true")
        set("allow_audio_only", "true")
        set("fast_bread", "true")
        set("include_unavailable", "true")
        set("supported_codecs", supportedCodecsQueryValue)
        return items
    }

    public static func ensuringPlaylistQueryItems(_ url: URL) -> URL? {
        var comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let existing = comps?.queryItems
        comps?.queryItems = playlistQueryItems(existing: existing)
        return comps?.url
    }
}
