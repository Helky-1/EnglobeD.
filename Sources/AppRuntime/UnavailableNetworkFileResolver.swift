import CoreModels
import Foundation

/// Network-share transports were removed; retain the resolver seam so playback
/// composition still type-checks while every network-file path fails fast.
public struct UnavailableNetworkFileResolver: MediaTransportNetworkFileResolving, Sendable {
    public init() {}

    public func resolve(_ locator: NetworkFileLocator) async throws -> MediaTransportResolvedSource {
        throw MediaTransportError.unsupportedCapability("network file playback")
    }
}