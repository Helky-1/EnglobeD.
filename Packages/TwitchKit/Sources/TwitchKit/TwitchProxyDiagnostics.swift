import Foundation

/// État d’un hôte proxy intégré — lecture seule, aucune requête réseau.
public struct TwitchProxyHostDiagnostic: Sendable, Equatable {
    public enum Status: Sendable, Equatable {
        case recentlyValid(at: Date)
        case failedUntil(Date)
        case unknown
    }

    public let host: String
    public let baseURL: String
    public let status: Status
    public let lastMaxVideoHeight: Int?
    public let lastLatencySeconds: TimeInterval?

    public init(
        host: String,
        baseURL: String,
        status: Status,
        lastMaxVideoHeight: Int?,
        lastLatencySeconds: TimeInterval?
    ) {
        self.host = host
        self.baseURL = baseURL
        self.status = status
        self.lastMaxVideoHeight = lastMaxVideoHeight
        self.lastLatencySeconds = lastLatencySeconds
    }
}

public enum TwitchProxyDiagnostics {
    /// Snapshot des hôtes intégrés à partir de `ProxyHealth` uniquement (pas de réseau).
    public static func builtinHosts(
        health: ProxyHealth = TwitchProxyConfig.health,
        bases: [String] = TwitchProxyConfig.livePlaylistBases,
        now: Date = Date()
    ) async -> [TwitchProxyHostDiagnostic] {
        let snapshots = await health.allSnapshots()
        return bases.compactMap { base -> TwitchProxyHostDiagnostic? in
            guard let host = URL(string: base)?.host?.lowercased() else { return nil }
            let snap = snapshots[host]
            let status: TwitchProxyHostDiagnostic.Status
            if let until = snap?.failedUntil, until > now {
                status = .failedUntil(until)
            } else if let at = snap?.lastSuccessAt {
                status = .recentlyValid(at: at)
            } else {
                status = .unknown
            }
            return TwitchProxyHostDiagnostic(
                host: host,
                baseURL: base,
                status: status,
                lastMaxVideoHeight: snap?.lastMaxVideoHeight,
                lastLatencySeconds: snap?.lastLatencySeconds
            )
        }
    }
}
