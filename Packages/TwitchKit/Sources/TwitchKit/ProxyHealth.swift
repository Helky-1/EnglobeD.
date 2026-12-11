import Foundation

/// Santé des hôtes proxy community (TTL échec 10 min) + métriques pour diagnostics.
public actor ProxyHealth {
    public static let shared = ProxyHealth()
    public static let failureTTL: TimeInterval = 10 * 60

    public struct HostSnapshot: Sendable, Equatable {
        public var failedUntil: Date?
        public var lastMaxVideoHeight: Int?
        public var lastLatencySeconds: TimeInterval?
        public var lastSuccessAt: Date?

        public init(
            failedUntil: Date? = nil,
            lastMaxVideoHeight: Int? = nil,
            lastLatencySeconds: TimeInterval? = nil,
            lastSuccessAt: Date? = nil
        ) {
            self.failedUntil = failedUntil
            self.lastMaxVideoHeight = lastMaxVideoHeight
            self.lastLatencySeconds = lastLatencySeconds
            self.lastSuccessAt = lastSuccessAt
        }
    }

    private var hosts: [String: HostSnapshot] = [:]
    private var clock: @Sendable () -> Date

    public init(clock: @escaping @Sendable () -> Date = { Date() }) {
        self.clock = clock
    }

    public func setClock(_ clock: @escaping @Sendable () -> Date) {
        self.clock = clock
    }

    public func markFailed(_ host: String?) {
        guard let key = normalized(host) else { return }
        var snap = hosts[key] ?? HostSnapshot()
        snap.failedUntil = clock().addingTimeInterval(Self.failureTTL)
        hosts[key] = snap
    }

    public func clearFailed(_ host: String?) {
        guard let key = normalized(host) else { return }
        guard var snap = hosts[key] else { return }
        snap.failedUntil = nil
        hosts[key] = snap
    }

    public func isFailed(_ host: String?) -> Bool {
        guard let key = normalized(host) else { return false }
        guard var snap = hosts[key], let until = snap.failedUntil else { return false }
        if clock() >= until {
            snap.failedUntil = nil
            hosts[key] = snap
            return false
        }
        return true
    }

    public func rememberSuccess(
        host: String?,
        maxVideoHeight: Int? = nil,
        latencySeconds: TimeInterval? = nil
    ) {
        guard let key = normalized(host) else { return }
        var snap = hosts[key] ?? HostSnapshot()
        snap.failedUntil = nil
        snap.lastSuccessAt = clock()
        if let maxVideoHeight { snap.lastMaxVideoHeight = maxVideoHeight }
        if let latencySeconds { snap.lastLatencySeconds = latencySeconds }
        hosts[key] = snap
    }

    public func snapshot(for host: String?) -> HostSnapshot? {
        guard let key = normalized(host) else { return nil }
        _ = isFailed(key) // expire TTL si besoin
        return hosts[key]
    }

    public func allSnapshots() -> [String: HostSnapshot] {
        for key in Array(hosts.keys) {
            _ = isFailed(key)
        }
        return hosts
    }

    /// Remise à zéro pour l’UI / tests.
    public func reset() {
        hosts.removeAll()
    }

    private func normalized(_ host: String?) -> String? {
        guard let host = host?.lowercased().trimmingCharacters(in: .whitespacesAndNewlines),
              !host.isEmpty
        else { return nil }
        return host
    }
}
