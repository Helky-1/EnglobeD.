import Foundation

/// Per-addon failure captured while aggregating results.
public struct AddonFailure: Sendable, Equatable {
    public var addonID: String
    public var duration: TimeInterval
    public var cause: StremioError

    public init(addonID: String, duration: TimeInterval, cause: StremioError) {
        self.addonID = addonID
        self.duration = duration
        self.cause = cause
    }

    /// Compatibility with earlier Englobed callers.
    public var transportURL: String { addonID }
    public var error: StremioError { cause }

    public init(transportURL: String, addonID: String? = nil, error: StremioError) {
        self.addonID = addonID ?? transportURL
        self.duration = 0
        self.cause = error
    }
}

/// Partial aggregation result: successes plus isolated failures.
public struct AggregatedResult<T: Sendable>: Sendable {
    public var items: [T]
    public var failures: [AddonFailure]

    public init(items: [T] = [], failures: [AddonFailure] = []) {
        self.items = items
        self.failures = failures
    }
}

extension AggregatedResult: Equatable where T: Equatable {}

extension AggregatedResult where T == MetaPreview {
    public var metas: [MetaPreview] { items }
}

/// Queries multiple addons with bounded parallelism, failure isolation, and cache.
public actor AddonAggregator {
    public static let defaultMaxConcurrent = 6
    public static let maxParallelAddons = 6

    private var addons: [AddonDescriptor]
    private let transport: any HTTPTransport
    private let cache: AddonCache
    private let maxConcurrent: Int
    private let logger: any StremioLogger

    public init(
        addons: [AddonDescriptor] = [],
        transport: any HTTPTransport = URLSessionTransport(),
        cache: AddonCache = AddonCache(),
        maxConcurrent: Int = AddonAggregator.defaultMaxConcurrent,
        logger: any StremioLogger = NoOpStremioLogger()
    ) {
        self.addons = addons
        self.transport = transport
        self.cache = cache
        self.maxConcurrent = max(1, maxConcurrent)
        self.logger = logger
    }

    /// Compatibility initializer used by ProviderStremio.
    public init(
        transport: any HTTPTransport = URLSessionTransport(),
        timeout: TimeInterval = 10,
        maxParallel: Int = AddonAggregator.maxParallelAddons,
        manifestTTL: TimeInterval = 3600,
        catalogTTL: TimeInterval = 300,
        clock: @escaping @Sendable () -> Date = { Date() }
    ) {
        _ = timeout
        _ = manifestTTL
        _ = catalogTTL
        _ = clock
        self.init(
            addons: [],
            transport: transport,
            cache: AddonCache(clock: clock),
            maxConcurrent: maxParallel
        )
    }

    public func updateAddons(_ addons: [AddonDescriptor]) {
        self.addons = addons
    }

    public func catalogPage(
        addon: AddonDescriptor,
        catalog: CatalogDefinition,
        skip: Int = 0,
        genre: String? = nil
    ) async throws -> [MetaPreview] {
        try Task.checkCancellation()
        var extra: [String: String] = [:]
        if skip > 0 { extra["skip"] = String(skip) }
        if let genre, !genre.isEmpty { extra["genre"] = genre }
        let client = makeClient(for: addon)
        return try await client.catalog(type: catalog.type, id: catalog.id, extra: extra)
    }

    public func search(
        query: String,
        types: [String]? = nil
    ) async -> AggregatedResult<MetaPreview> {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return AggregatedResult()
        }

        struct Job: Sendable {
            let addon: AddonDescriptor
            let catalog: CatalogDefinition
        }

        var jobs: [Job] = []
        for addon in addons {
            for catalog in AddonCapabilities.searchCatalogs(manifest: addon.manifest) {
                if let types, !types.isEmpty, !types.contains(catalog.type) {
                    continue
                }
                jobs.append(Job(addon: addon, catalog: catalog))
            }
        }

        let transport = self.transport
        let cache = self.cache
        let logger = self.logger
        let results = await mapJobs(jobs, id: { $0.addon.manifest.id }) { job in
            let client = AddonClient(
                transportURL: job.addon.transportUrl,
                transport: transport,
                cache: cache,
                logger: logger,
                addonID: job.addon.manifest.id
            )
            return try await client.catalog(
                type: job.catalog.type,
                id: job.catalog.id,
                extra: ["search": trimmed]
            )
        }

        return dedupeMetas(results)
    }

    public func meta(type: String, id: String) async -> MetaDetail? {
        for addon in addons {
            guard AddonCapabilities.supports(
                manifest: addon.manifest,
                resource: "meta",
                type: type,
                idPrefix: id
            ) else { continue }
            do {
                try Task.checkCancellation()
                let client = makeClient(for: addon)
                return try await client.meta(type: type, id: id)
            } catch is CancellationError {
                return nil
            } catch {
                logger.warning("meta failed for \(addon.manifest.id)")
                continue
            }
        }
        return nil
    }

    public func subtitles(
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) async -> AggregatedResult<SubtitleItem> {
        let capable = addons.filter {
            AddonCapabilities.supports(
                manifest: $0.manifest,
                resource: "subtitles",
                type: type,
                idPrefix: id
            )
        }
        let transport = self.transport
        let cache = self.cache
        let logger = self.logger
        let results = await mapJobs(capable, id: { $0.manifest.id }) { addon in
            let client = AddonClient(
                transportURL: addon.transportUrl,
                transport: transport,
                cache: cache,
                logger: logger,
                addonID: addon.manifest.id
            )
            return try await client.subtitles(type: type, id: id, extra: extra)
        }
        var items: [SubtitleItem] = []
        var seen = Set<String>()
        var failures: [AddonFailure] = []
        for result in results {
            switch result {
            case .success(_, let list):
                for item in list where seen.insert(item.id).inserted {
                    items.append(item)
                }
            case .failure(let failure):
                failures.append(failure)
            }
        }
        return AggregatedResult(items: items, failures: failures)
    }

    public func streams(type: String, id: String) async -> StreamResolution {
        let capable = addons.filter {
            AddonCapabilities.supports(
                manifest: $0.manifest,
                resource: "stream",
                type: type,
                idPrefix: id
            )
        }
        let transport = self.transport
        let cache = self.cache
        let logger = self.logger
        let results = await mapJobs(capable, id: { $0.manifest.id }) { addon -> AddonStreams in
            let client = AddonClient(
                transportURL: addon.transportUrl,
                transport: transport,
                cache: cache,
                logger: logger,
                addonID: addon.manifest.id
            )
            let streams = try await client.streams(type: type, id: id)
            let resolved = streams.map { stream in
                ResolvedStream(
                    stream: stream,
                    playability: StreamPlayability.classify(stream),
                    requestHeaders: stream.playerRequestHeaders
                )
            }
            return AddonStreams(
                addonID: addon.manifest.id,
                addonName: addon.manifest.name,
                transportURL: addon.transportUrl,
                streams: resolved
            )
        }
        return assembleStreams(results)
    }

    /// Yields stream groups as each capable addon finishes (completion order).
    public func streamGroups(type: String, id: String) -> AsyncStream<AddonStreams> {
        let capable = addons.filter {
            AddonCapabilities.supports(
                manifest: $0.manifest,
                resource: "stream",
                type: type,
                idPrefix: id
            )
        }
        let transport = self.transport
        let cache = self.cache
        let logger = self.logger
        let maxConcurrent = self.maxConcurrent
        return AsyncStream { continuation in
            let task = Task {
                await withTaskGroup(of: AddonStreams?.self) { group in
                    var nextIndex = 0
                    var inFlight = 0

                    func enqueue() {
                        while inFlight < maxConcurrent, nextIndex < capable.count {
                            let addon = capable[nextIndex]
                            nextIndex += 1
                            inFlight += 1
                            group.addTask {
                                do {
                                    try Task.checkCancellation()
                                    let client = AddonClient(
                                        transportURL: addon.transportUrl,
                                        transport: transport,
                                        cache: cache,
                                        logger: logger,
                                        addonID: addon.manifest.id
                                    )
                                    let streams = try await client.streams(type: type, id: id)
                                    let resolved = streams.map { stream in
                                        ResolvedStream(
                                            stream: stream,
                                            playability: StreamPlayability.classify(stream),
                                            requestHeaders: stream.playerRequestHeaders
                                        )
                                    }
                                    return AddonStreams(
                                        addonID: addon.manifest.id,
                                        addonName: addon.manifest.name,
                                        transportURL: addon.transportUrl,
                                        streams: resolved
                                    )
                                } catch {
                                    return nil
                                }
                            }
                        }
                    }

                    enqueue()
                    for await value in group {
                        inFlight -= 1
                        if Task.isCancelled {
                            group.cancelAll()
                            break
                        }
                        if let value {
                            continuation.yield(value)
                        }
                        enqueue()
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    // MARK: - Compatibility wrappers used by ProviderStremio

    public func catalog(
        addons transportURLs: [String],
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) async -> AggregatedResult<MetaPreview> {
        let transport = self.transport
        let cache = self.cache
        let logger = self.logger
        let results = await mapJobs(transportURLs, id: { $0 }) { urlString in
            let client = AddonClient(
                transportURL: urlString,
                transport: transport,
                cache: cache,
                logger: logger
            )
            return try await client.catalog(type: type, id: id, extra: extra)
        }
        return dedupeMetas(results)
    }

    public func streams(
        addons transportURLs: [String],
        type: String,
        id: String
    ) async -> StreamResolution {
        let transport = self.transport
        let cache = self.cache
        let logger = self.logger
        let results = await mapJobs(transportURLs, id: { $0 }) { urlString -> AddonStreams in
            let client = AddonClient(
                transportURL: urlString,
                transport: transport,
                cache: cache,
                logger: logger
            )
            let manifest = try await client.manifest()
            let streams = try await client.streams(type: type, id: id)
            let resolved = streams.map {
                ResolvedStream(
                    stream: $0,
                    playability: StreamPlayability.classify($0),
                    requestHeaders: $0.playerRequestHeaders
                )
            }
            return AddonStreams(
                addonID: manifest.id,
                addonName: manifest.name,
                transportURL: urlString,
                streams: resolved
            )
        }
        return assembleStreams(results)
    }

    public func clearCaches() async {
        await cache.invalidateAll()
    }

    public func manifest(for transportURL: String) async throws -> AddonManifest {
        let client = AddonClient(
            transportURL: transportURL,
            transport: transport,
            cache: cache,
            logger: logger
        )
        return try await client.manifest()
    }

    // MARK: - Internals

    private enum JobOutcome<Value: Sendable>: Sendable {
        case success(String, Value)
        case failure(AddonFailure)
    }

    private func makeClient(for addon: AddonDescriptor) -> AddonClient {
        AddonClient(
            transportURL: addon.transportUrl,
            transport: transport,
            cache: cache,
            logger: logger,
            addonID: addon.manifest.id
        )
    }

    private func dedupeMetas(_ results: [JobOutcome<[MetaPreview]>]) -> AggregatedResult<MetaPreview> {
        var items: [MetaPreview] = []
        var seen = Set<String>()
        var failures: [AddonFailure] = []
        for result in results {
            switch result {
            case .success(_, let metas):
                for meta in metas {
                    let key = "\(meta.type)|\(meta.id)"
                    if seen.insert(key).inserted {
                        items.append(meta)
                    }
                }
            case .failure(let failure):
                failures.append(failure)
            }
        }
        return AggregatedResult(items: items, failures: failures)
    }

    private func assembleStreams(_ results: [JobOutcome<AddonStreams>]) -> StreamResolution {
        var groups: [AddonStreams] = []
        var failures: [AddonFailure] = []
        for result in results {
            switch result {
            case .success(_, let group):
                groups.append(group)
            case .failure(let failure):
                failures.append(failure)
            }
        }
        return StreamResolution(groups: groups, failures: failures)
    }

    private func mapJobs<Job: Sendable, Value: Sendable>(
        _ jobs: [Job],
        id: @escaping @Sendable (Job) -> String,
        work: @escaping @Sendable (Job) async throws -> Value
    ) async -> [JobOutcome<Value>] {
        var outcomes: [JobOutcome<Value>?] = Array(repeating: nil, count: jobs.count)
        await withTaskGroup(of: (Int, JobOutcome<Value>).self) { group in
            var nextIndex = 0
            var inFlight = 0

            func enqueue() {
                while inFlight < maxConcurrent, nextIndex < jobs.count {
                    let index = nextIndex
                    let job = jobs[index]
                    nextIndex += 1
                    inFlight += 1
                    group.addTask {
                        let started = Date()
                        let jobID = id(job)
                        do {
                            try Task.checkCancellation()
                            let value = try await work(job)
                            return (index, .success(jobID, value))
                        } catch is CancellationError {
                            return (index, .failure(AddonFailure(
                                addonID: jobID,
                                duration: Date().timeIntervalSince(started),
                                cause: .cancelled
                            )))
                        } catch let error as StremioError {
                            return (index, .failure(AddonFailure(
                                addonID: jobID,
                                duration: Date().timeIntervalSince(started),
                                cause: error
                            )))
                        } catch {
                            return (index, .failure(AddonFailure(
                                addonID: jobID,
                                duration: Date().timeIntervalSince(started),
                                cause: .network(.unknown)
                            )))
                        }
                    }
                }
            }

            enqueue()
            for await (index, outcome) in group {
                outcomes[index] = outcome
                inFlight -= 1
                if Task.isCancelled {
                    group.cancelAll()
                }
                enqueue()
            }
        }
        return outcomes.compactMap { $0 }
    }
}
