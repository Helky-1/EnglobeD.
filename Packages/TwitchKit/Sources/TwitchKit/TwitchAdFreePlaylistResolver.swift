import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct TwitchResolvedMaster: Sendable {
    public let url: URL
    public let playlistBody: String
    /// Plus haute hauteur vidéo détectée dans le master (ex. 1440).
    public let maxVideoHeight: Int?

    public init(url: URL, playlistBody: String, maxVideoHeight: Int? = nil) {
        self.url = url
        self.playlistBody = playlistBody
        self.maxVideoHeight = maxVideoHeight
            ?? TwitchHLSMasterParser.maxVideoHeight(body: playlistBody, masterURL: url)
    }

    public var has1440p: Bool { (maxVideoHeight ?? 0) >= 1440 }
}

/// Résout un master HLS via proxies community (pas de fallback Usher).
/// Race parallèle + choix du ladder le plus haut (1440p si un proxy le renvoie).
public enum TwitchAdFreePlaylistResolver {
    public static let perProxyTimeout: TimeInterval = 3
    /// Hauteur à partir de laquelle on arrête d’attendre d’autres proxies.
    public static let enhancedBroadcastingHeight = 1440

    private final class RedirectGuard: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        func urlSession(
            _ session: URLSession,
            task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest
        ) async -> URLRequest? {
            if TwitchProxyConfig.isTwitchAdBearingPlaylistHost(request.url?.host) {
                TwitchLog.warning("proxy redirect to Twitch host cancelled")
                return nil
            }
            return request
        }
    }

    private static let redirectGuard = RedirectGuard()

    private static let defaultSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = perProxyTimeout
        config.timeoutIntervalForResource = perProxyTimeout
        #if canImport(Darwin)
        config.waitsForConnectivity = false
        #endif
        config.httpShouldSetCookies = false
        return URLSession(configuration: config, delegate: redirectGuard, delegateQueue: nil)
    }()

    public static var transport: any TwitchPlaylistTransporting {
        get { TransportBox.shared.get() }
        set { TransportBox.shared.set(newValue) }
    }

    private final class TransportBox: @unchecked Sendable {
        static let shared = TransportBox()
        private let lock = NSLock()
        private var value: any TwitchPlaylistTransporting =
            URLSessionPlaylistTransport(session: defaultSession)
        func get() -> any TwitchPlaylistTransporting {
            lock.lock(); defer { lock.unlock() }
            return value
        }
        func set(_ newValue: any TwitchPlaylistTransporting) {
            lock.lock(); defer { lock.unlock() }
            value = newValue
        }
    }

    public static let streamHeaders: [String: String] = [
        "Referer": "https://player.twitch.tv",
        "Origin": "https://player.twitch.tv",
        "User-Agent": TwitchConfig.gqlUserAgent,
    ]

    public static func resolveMasterURL(
        for channel: String,
        customTemplate: String? = nil
    ) async throws -> URL {
        try await resolveMaster(for: channel, customTemplate: customTemplate).url
    }

    public static func resolveMaster(
        for channel: String,
        customTemplate: String? = nil
    ) async throws -> TwitchResolvedMaster {
        let login = channel.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !login.isEmpty else { throw TwitchError.notFound }

        let template = customTemplate
            ?? TwitchProxyConfig.store.string(forKey: TwitchProxyConfig.customPlaylistProxyURLKey)
            ?? ""
        if let customURL = TwitchProxyConfig.expandCustomTemplate(template, channel: login) {
            switch await probe(customURL) {
            case .success(let candidate):
                return try await accepted(candidate)
            case .notFound:
                break
            case .passthrough:
                await TwitchProxyConfig.markFailedProxyHost(customURL.host)
            case .failed:
                await TwitchProxyConfig.markFailedProxyHost(customURL.host)
            }
        }

        let urls = await TwitchProxyConfig.builtinCandidateURLs(for: login)
        guard !urls.isEmpty else { throw TwitchError.proxyUnavailable }

        let preferredHost = urls.first?.host?.lowercased()
        let outcome = await raceBest(urls: urls, preferredHost: preferredHost)

        switch outcome {
        case .success(let candidate):
            return try await accepted(candidate)
        case .notFound:
            throw TwitchError.notFound
        case .passthrough:
            throw TwitchError.proxyPassthrough
        case .failed:
            throw TwitchError.proxyUnavailable
        }
    }

    /// Parmi un proxy parmi plusieurs : meilleur `maxVideoHeight`, sticky host en tie-break.
    public static func pickBestCandidate(
        _ candidates: [ProxyPlaylistCandidate],
        preferredHost: String?
    ) -> ProxyPlaylistCandidate? {
        guard !candidates.isEmpty else { return nil }
        let preferred = preferredHost?.lowercased()
        return candidates.max { a, b in
            if a.maxVideoHeight != b.maxVideoHeight {
                return a.maxVideoHeight < b.maxVideoHeight
            }
            let aPreferred = preferred.map { a.url.host?.lowercased() == $0 } ?? false
            let bPreferred = preferred.map { b.url.host?.lowercased() == $0 } ?? false
            if aPreferred != bPreferred { return !aPreferred && bPreferred }
            return false
        }
    }

    private static func accepted(_ candidate: ProxyPlaylistCandidate) async throws -> TwitchResolvedMaster {
        guard TwitchProxyConfig.isAllowedPlaylistMasterURL(candidate.url) else {
            throw TwitchError.proxyUnavailable
        }
        await TwitchProxyConfig.rememberValidProxyHost(
            from: candidate.url,
            maxVideoHeight: candidate.maxVideoHeight,
            latencySeconds: candidate.latencySeconds
        )
        return TwitchResolvedMaster(
            url: candidate.url,
            playlistBody: candidate.body,
            maxVideoHeight: candidate.maxVideoHeight
        )
    }

    enum ProbeOutcome: Sendable {
        case success(ProxyPlaylistCandidate)
        case notFound(URL)
        case passthrough(URL)
        case failed(URL, String)
    }

    static func raceBest(
        urls: [URL],
        preferredHost: String?,
        transport: (any TwitchPlaylistTransporting)? = nil
    ) async -> ProbeOutcome {
        let transport = transport ?? Self.transport
        return await withTaskGroup(of: ProbeOutcome.self, returning: ProbeOutcome.self) { group in
            for url in urls {
                group.addTask { await probe(url, transport: transport) }
            }

            var successes: [ProxyPlaylistCandidate] = []
            var notFound = 0
            var passthrough = 0
            var failed = 0
            var completed = 0

            for await outcome in group {
                completed += 1
                switch outcome {
                case .success(let candidate):
                    successes.append(candidate)
                    if candidate.maxVideoHeight >= enhancedBroadcastingHeight {
                        group.cancelAll()
                        if let best = pickBestCandidate(successes, preferredHost: preferredHost) {
                            return .success(best)
                        }
                    }
                case .notFound:
                    // 404 = chaîne offline / absente : ne pas blacklister le proxy.
                    notFound += 1
                case .passthrough(let url):
                    passthrough += 1
                    await TwitchProxyConfig.markFailedProxyHost(url.host)
                case .failed(let url, _):
                    failed += 1
                    await TwitchProxyConfig.markFailedProxyHost(url.host)
                }
            }

            if let best = pickBestCandidate(successes, preferredHost: preferredHost) {
                return .success(best)
            }
            if notFound > 0, failed == 0, passthrough == 0, notFound == completed {
                return .notFound(urls[0])
            }
            if passthrough > 0, successes.isEmpty {
                return .passthrough(urls[0])
            }
            return .failed(urls[0], "all failed")
        }
    }

    static func probe(
        _ url: URL,
        transport: (any TwitchPlaylistTransporting)? = nil
    ) async -> ProbeOutcome {
        guard TwitchProxyConfig.isAllowedPlaylistMasterURL(url) else {
            return .failed(url, "first-party host")
        }
        // Confidentialité : jamais d’Authorization OAuth vers un proxy community.
        var request = URLRequest(url: url)
        request.timeoutInterval = perProxyTimeout
        let headers = TwitchOAuthHeaderPolicy.mergingPlaybackHeaders(
            streamHeaders,
            oauthToken: nil,
            for: url
        )
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        assert(request.value(forHTTPHeaderField: "Authorization") == nil)
        let requestToSend = request
        let activeTransport = transport ?? Self.transport

        let started = Date()
        do {
            let (data, response) = try await withTimeout(perProxyTimeout) {
                try await activeTransport.data(for: requestToSend)
            }
            let latency = Date().timeIntervalSince(started)
            guard let http = response as? HTTPURLResponse else {
                return .failed(url, "bad response")
            }
            if http.statusCode == 404 { return .notFound(url) }
            guard (200...299).contains(http.statusCode),
                  let body = String(data: data, encoding: .utf8),
                  body.contains("#EXTM3U")
            else {
                return .failed(url, "status \(http.statusCode)")
            }
            if TwitchProxyConfig.masterPassesThroughTwitchCDN(body: body, masterURL: url) {
                return .passthrough(url)
            }
            let height = TwitchHLSMasterParser.maxVideoHeight(body: body, masterURL: url) ?? 0
            return .success(ProxyPlaylistCandidate(
                url: url,
                body: body,
                maxVideoHeight: height,
                latencySeconds: latency
            ))
        } catch is CancellationError {
            return .failed(url, "cancelled")
        } catch {
            return .failed(url, error.localizedDescription)
        }
    }

    private static func withTimeout<T: Sendable>(
        _ seconds: TimeInterval,
        operation: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask {
                try await operation()
            }
            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                throw TwitchError.message("proxy timeout")
            }
            guard let first = try await group.next() else {
                throw TwitchError.message("proxy timeout")
            }
            group.cancelAll()
            return first
        }
    }
}

public struct ProxyPlaylistCandidate: Sendable, Equatable {
    public let url: URL
    public let body: String
    public let maxVideoHeight: Int
    public let latencySeconds: TimeInterval?

    public init(
        url: URL,
        body: String,
        maxVideoHeight: Int,
        latencySeconds: TimeInterval? = nil
    ) {
        self.url = url
        self.body = body
        self.maxVideoHeight = maxVideoHeight
        self.latencySeconds = latencySeconds
    }
}
