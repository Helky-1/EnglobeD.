import Foundation

/// Resolves streams across the user's addons without scoring or reordering.
///
/// Order is always the user's addon order. Auto-selection is the first
/// `.directHTTP` stream encountered. Non-playable classes are kept for a
/// greyed-out UI presentation.
public actor StreamResolver {
    private let aggregator: AddonAggregator

    public init(aggregator: AddonAggregator) {
        self.aggregator = aggregator
    }

    public init(
        transport: any HTTPTransport = URLSessionTransport(),
        timeout: TimeInterval = AddonClient.defaultTimeout,
        maxParallel: Int = AddonAggregator.maxParallelAddons
    ) {
        self.aggregator = AddonAggregator(
            transport: transport,
            timeout: timeout,
            maxParallel: maxParallel
        )
    }

    public func resolve(
        addons: [String],
        type: String,
        id: String
    ) async -> AggregatedStreams {
        return await aggregator.streams(addons: addons, type: type, id: id)
    }

    /// First playable (`.directHTTP`) stream in user addon order, if any.
    public func autoSelect(
        addons: [String],
        type: String,
        id: String
    ) async -> ClassifiedStream? {
        let aggregated = await resolve(addons: addons, type: type, id: id)
        return Self.firstPlayable(in: aggregated.groups)
    }

    public static func firstPlayable(in groups: [AddonStreamGroup]) -> ClassifiedStream? {
        for group in groups {
            if let playable = group.streams.first(where: { $0.playability.isPlayable }) {
                return playable
            }
        }
        return nil
    }

    public static func classify(_ stream: Stream) -> ClassifiedStream {
        ClassifiedStream(stream: stream, playability: stream.playabilityClass)
    }
}
