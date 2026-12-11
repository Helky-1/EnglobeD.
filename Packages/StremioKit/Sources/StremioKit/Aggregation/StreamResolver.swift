import Foundation

public struct ResolvedStream: Sendable, Equatable {
    public var stream: Stream
    public var playability: StreamPlayability
    public var requestHeaders: [String: String]

    public init(
        stream: Stream,
        playability: StreamPlayability,
        requestHeaders: [String: String] = [:]
    ) {
        self.stream = stream
        self.playability = playability
        self.requestHeaders = requestHeaders
    }
}

public struct AddonStreams: Sendable, Equatable {
    public var addonID: String
    public var addonName: String
    public var transportURL: String
    public var streams: [ResolvedStream]

    public init(
        addonID: String,
        addonName: String,
        transportURL: String = "",
        streams: [ResolvedStream] = []
    ) {
        self.addonID = addonID
        self.addonName = addonName
        self.transportURL = transportURL
        self.streams = streams
    }
}

public struct StreamResolution: Sendable, Equatable {
    public var groups: [AddonStreams]
    public var failures: [AddonFailure]

    public init(groups: [AddonStreams] = [], failures: [AddonFailure] = []) {
        self.groups = groups
        self.failures = failures
    }
}

/// Resolves streams across the user's addons without scoring or reordering.
public actor StreamResolver {
    private let aggregator: AddonAggregator

    public init(aggregator: AddonAggregator) {
        self.aggregator = aggregator
    }

    public init(
        addons: [AddonDescriptor] = [],
        transport: any HTTPTransport = URLSessionTransport(),
        cache: AddonCache = AddonCache(),
        maxConcurrent: Int = AddonAggregator.defaultMaxConcurrent
    ) {
        self.aggregator = AddonAggregator(
            addons: addons,
            transport: transport,
            cache: cache,
            maxConcurrent: maxConcurrent
        )
    }

    public init(
        transport: any HTTPTransport = URLSessionTransport(),
        timeout: TimeInterval = 10,
        maxParallel: Int = AddonAggregator.maxParallelAddons
    ) {
        self.aggregator = AddonAggregator(
            transport: transport,
            timeout: timeout,
            maxParallel: maxParallel
        )
    }

    public func resolve(type: String, id: String) async -> StreamResolution {
        await aggregator.streams(type: type, id: id)
    }

    public func resolve(
        addons: [String],
        type: String,
        id: String
    ) async -> StreamResolution {
        await aggregator.streams(addons: addons, type: type, id: id)
    }

    /// Progressive stream resolution for UI.
    public func resolveStream(type: String, id: String) -> AsyncStream<AddonStreams> {
        AsyncStream { continuation in
            let task = Task {
                let stream = await aggregator.streamGroups(type: type, id: id)
                for await group in stream {
                    continuation.yield(group)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    public func autoSelect(
        addons: [String],
        type: String,
        id: String
    ) async -> ResolvedStream? {
        let aggregated = await resolve(addons: addons, type: type, id: id)
        return Self.autoSelection(aggregated)
    }

    public func autoSelection(_ resolution: StreamResolution) -> ResolvedStream? {
        Self.autoSelection(resolution)
    }

    public static func autoSelection(_ resolution: StreamResolution) -> ResolvedStream? {
        for group in resolution.groups {
            if let playable = group.streams.first(where: { $0.playability == .directHTTP }) {
                return playable
            }
        }
        return nil
    }

    public static func firstPlayable(in groups: [AddonStreams]) -> ResolvedStream? {
        autoSelection(StreamResolution(groups: groups))
    }

    public static func classify(_ stream: Stream) -> ResolvedStream {
        ResolvedStream(
            stream: stream,
            playability: StreamPlayability.classify(stream),
            requestHeaders: stream.playerRequestHeaders
        )
    }
}

/// Compatibility aliases.
public typealias ClassifiedStream = ResolvedStream
public typealias AddonStreamGroup = AddonStreams
public typealias AggregatedStreams = StreamResolution
public typealias AggregatedMetas = AggregatedResult<MetaPreview>
public typealias CatalogExtra = ExtraDefinition
public typealias AddonCatalog = CatalogDefinition
public typealias AddonResource = ResourceDeclaration
public typealias MetaVideo = Video
public typealias AddonURLBuilder = AddonURL
