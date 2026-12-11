import Foundation

public enum AddonCacheKind: String, Sendable, Equatable {
    case manifest
    case catalog
    case meta
    case stream
}

/// In-memory LRU cache with per-kind TTLs. Streams are never cached.
public actor AddonCache {
    public static let defaultCapacity = 64

    public static let manifestTTL: TimeInterval = 3600
    public static let catalogTTL: TimeInterval = 300
    public static let metaTTL: TimeInterval = 900
    /// Streams must never be cached.
    public static let streamTTL: TimeInterval = 0

    private struct Entry: Sendable {
        var data: Data
        var kind: AddonCacheKind
        var expiresAt: Date
        var lastAccess: Date
    }

    private let capacity: Int
    private let clock: @Sendable () -> Date
    private var storage: [String: Entry] = [:]

    public init(
        capacity: Int = AddonCache.defaultCapacity,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.capacity = max(1, capacity)
        self.clock = clock
    }

    public func value(for url: URL, kind: AddonCacheKind) -> Data? {
        if kind == .stream { return nil }
        let key = url.absoluteString
        guard var entry = storage[key], entry.kind == kind else { return nil }
        let now = clock()
        guard entry.expiresAt > now else {
            storage.removeValue(forKey: key)
            return nil
        }
        entry.lastAccess = now
        storage[key] = entry
        return entry.data
    }

    public func store(_ data: Data, for url: URL, kind: AddonCacheKind) {
        guard kind != .stream else { return }
        let ttl = ttl(for: kind)
        guard ttl > 0 else { return }
        let now = clock()
        storage[url.absoluteString] = Entry(
            data: data,
            kind: kind,
            expiresAt: now.addingTimeInterval(ttl),
            lastAccess: now
        )
        evictIfNeeded()
    }

    public func invalidate(addonBaseURL: URL) {
        let prefix = addonBaseURL.absoluteString
        storage = storage.filter { !$0.key.hasPrefix(prefix) }
    }

    public func invalidateAll() {
        storage.removeAll()
    }

    public func count() -> Int {
        storage.count
    }

    private func ttl(for kind: AddonCacheKind) -> TimeInterval {
        switch kind {
        case .manifest: return Self.manifestTTL
        case .catalog: return Self.catalogTTL
        case .meta: return Self.metaTTL
        case .stream: return Self.streamTTL
        }
    }

    private func evictIfNeeded() {
        guard storage.count > capacity else { return }
        let sorted = storage.sorted { $0.value.lastAccess < $1.value.lastAccess }
        let overflow = storage.count - capacity
        for index in 0..<overflow {
            storage.removeValue(forKey: sorted[index].key)
        }
    }
}
