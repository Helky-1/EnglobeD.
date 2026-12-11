import Foundation

/// Per-addon failure captured while aggregating results.
public struct AddonFailure: Sendable, Equatable {
    public var transportURL: String
    public var addonID: String?
    public var error: StremioError

    public init(transportURL: String, addonID: String? = nil, error: StremioError) {
        self.transportURL = transportURL
        self.addonID = addonID
        self.error = error
    }
}

/// Partial aggregation result: successes plus isolated failures.
public struct AggregatedMetas: Sendable, Equatable {
    public var metas: [MetaPreview]
    public var failures: [AddonFailure]

    public init(metas: [MetaPreview] = [], failures: [AddonFailure] = []) {
        self.metas = metas
        self.failures = failures
    }
}

public struct AggregatedStreams: Sendable, Equatable {
    public var groups: [AddonStreamGroup]
    public var failures: [AddonFailure]

    public init(groups: [AddonStreamGroup] = [], failures: [AddonFailure] = []) {
        self.groups = groups
        self.failures = failures
    }
}

public struct AddonStreamGroup: Sendable, Equatable {
    public var transportURL: String
    public var addonID: String?
    public var addonName: String?
    public var streams: [ClassifiedStream]

    public init(
        transportURL: String,
        addonID: String? = nil,
        addonName: String? = nil,
        streams: [ClassifiedStream] = []
    ) {
        self.transportURL = transportURL
        self.addonID = addonID
        self.addonName = addonName
        self.streams = streams
    }
}

public struct ClassifiedStream: Sendable, Equatable {
    public var stream: Stream
    public var playability: PlayabilityClass

    public init(stream: Stream, playability: PlayabilityClass) {
        self.stream = stream
        self.playability = playability
    }
}

/// Queries multiple addons with bounded parallelism, failure isolation, and TTL caches.
public actor AddonAggregator {
    public static let maxParallelAddons = 6

    private let transport: any HTTPTransport
    private let timeout: TimeInterval
    private let maxParallel: Int
    private let manifestTTL: TimeInterval
    private let catalogTTL: TimeInterval
    private let clock: @Sendable () -> Date

    private var manifestCache: [String: CacheEntry<AddonManifest>] = [:]
    private var catalogCache: [String: CacheEntry<[MetaPreview]>] = [:]

    private struct CacheEntry<Value: Sendable>: Sendable {
        var value: Value
        var expiresAt: Date
    }

    public init(
        transport: any HTTPTransport = URLSessionTransport(),
        timeout: TimeInterval = AddonClient.defaultTimeout,
        maxParallel: Int = AddonAggregator.maxParallelAddons,
        manifestTTL: TimeInterval = 3600,
        catalogTTL: TimeInterval = 300,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.transport = transport
        self.timeout = timeout
        self.maxParallel = max(1, maxParallel)
        self.manifestTTL = manifestTTL
        self.catalogTTL = catalogTTL
        self.clock = clock
    }

    public func clearCaches() {
        manifestCache.removeAll()
        catalogCache.removeAll()
    }

    public func cachedManifest(for transportURL: String) -> AddonManifest? {
        guard let entry = manifestCache[transportURL], entry.expiresAt > clock() else {
            return nil
        }
        return entry.value
    }

    public func manifest(for transportURL: String) async throws -> AddonManifest {
        try Task.checkCancellation()
        if let cached = cachedManifest(for: transportURL) {
            return cached
        }
        let client = AddonClient(transportURL: transportURL, transport: transport, timeout: timeout)
        let manifest = try await client.manifest(forceRefresh: true)
        manifestCache[transportURL] = CacheEntry(
            value: manifest,
            expiresAt: clock().addingTimeInterval(manifestTTL)
        )
        return manifest
    }

    public func catalog(
        addons: [String],
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) async -> AggregatedMetas {
        let results = await mapAddons(addons) { transportURL in
            try await self.fetchCatalog(transportURL: transportURL, type: type, id: id, extra: extra)
        }
        var metas: [MetaPreview] = []
        var seen = Set<String>()
        var failures: [AddonFailure] = []
        for result in results {
            switch result {
            case .success(let items):
                for meta in items {
                    if seen.insert(meta.id).inserted {
                        metas.append(meta)
                    }
                }
            case .failure(let failure):
                failures.append(failure)
            }
        }
        return AggregatedMetas(metas: metas, failures: failures)
    }

    public func streams(
        addons: [String],
        type: String,
        id: String
    ) async -> AggregatedStreams {
        let results = await mapAddons(addons) { transportURL in
            try await self.fetchStreams(transportURL: transportURL, type: type, id: id)
        }
        var groups: [AddonStreamGroup] = []
        var failures: [AddonFailure] = []
        for result in results {
            switch result {
            case .success(let group):
                groups.append(group)
            case .failure(let failure):
                failures.append(failure)
            }
        }
        return AggregatedStreams(groups: groups, failures: failures)
    }

    // MARK: - Internals

    private enum AddonOutcome<Value: Sendable>: Sendable {
        case success(Value)
        case failure(AddonFailure)
    }

    private func fetchCatalog(
        transportURL: String,
        type: String,
        id: String,
        extra: [String: String]
    ) async throws -> [MetaPreview] {
        try Task.checkCancellation()
        let cacheKey = catalogCacheKey(transportURL: transportURL, type: type, id: id, extra: extra)
        if let entry = catalogCache[cacheKey], entry.expiresAt > clock() {
            return entry.value
        }
        let client = AddonClient(transportURL: transportURL, transport: transport, timeout: timeout)
        let metas = try await client.catalog(type: type, id: id, extra: extra)
        catalogCache[cacheKey] = CacheEntry(
            value: metas,
            expiresAt: clock().addingTimeInterval(catalogTTL)
        )
        return metas
    }

    private func fetchStreams(
        transportURL: String,
        type: String,
        id: String
    ) async throws -> AddonStreamGroup {
        try Task.checkCancellation()
        let client = AddonClient(transportURL: transportURL, transport: transport, timeout: timeout)
        let manifest = try? await manifest(for: transportURL)
        let streams = try await client.streams(type: type, id: id)
        let classified = streams.map {
            ClassifiedStream(stream: $0, playability: $0.playabilityClass)
        }
        return AddonStreamGroup(
            transportURL: transportURL,
            addonID: manifest?.id,
            addonName: manifest?.name,
            streams: classified
        )
    }

    private func catalogCacheKey(
        transportURL: String,
        type: String,
        id: String,
        extra: [String: String]
    ) -> String {
        let extraPart = extra.keys.sorted().map { "\($0)=\(extra[$0] ?? "")" }.joined(separator: "&")
        return "\(transportURL)|\(type)|\(id)|\(extraPart)"
    }

    private func mapAddons<Value: Sendable>(
        _ addons: [String],
        work: @escaping @Sendable (String) async throws -> Value
    ) async -> [AddonOutcome<Value>] {
        // Preserve user addon order in the returned array.
        var outcomes: [AddonOutcome<Value>?] = Array(repeating: nil, count: addons.count)
        await withTaskGroup(of: (Int, AddonOutcome<Value>).self) { group in
            var nextIndex = 0
            var inFlight = 0

            func enqueue() {
                while inFlight < maxParallel, nextIndex < addons.count {
                    let index = nextIndex
                    let url = addons[index]
                    nextIndex += 1
                    inFlight += 1
                    group.addTask {
                        do {
                            try Task.checkCancellation()
                            let value = try await work(url)
                            return (index, .success(value))
                        } catch is CancellationError {
                            return (index, .failure(AddonFailure(
                                transportURL: url,
                                error: .cancelled
                            )))
                        } catch let error as StremioError {
                            return (index, .failure(AddonFailure(
                                transportURL: url,
                                error: error
                            )))
                        } catch {
                            return (index, .failure(AddonFailure(
                                transportURL: url,
                                error: .network(error.localizedDescription)
                            )))
                        }
                    }
                }
            }

            enqueue()
            for await (index, outcome) in group {
                outcomes[index] = outcome
                inFlight -= 1
                enqueue()
            }
        }
        return outcomes.compactMap { $0 }
    }
}
