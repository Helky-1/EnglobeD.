import Foundation

/// Englobed keeps the network-file transport *types* for the player/external-
/// playback surface, but native share playback (SMB/NFS/WebDAV/…) is out of
/// scope. Resolvers therefore throw; the heavy Plozz transport stack is gone.
public protocol MediaTransportNetworkFileResolving: Sendable {
    func resolve(_ locator: NetworkFileLocator) async throws -> MediaTransportResolvedSource

    /// Same resolver without playback admission (share-scan safety). Default: self.
    func withoutPlaybackAdmission() -> any MediaTransportNetworkFileResolving
}

public extension MediaTransportNetworkFileResolving {
    func withoutPlaybackAdmission() -> any MediaTransportNetworkFileResolving { self }
}

/// Owns a resolved source lease until shutdown. Never constructed for Englobed
/// shares (resolvers throw); retained so Engine/external-playback type-check.
public final class MediaTransportResolvedSource: @unchecked Sendable {
    public let sourceLease: MediaTransportSourceLease
    public let wasPrepared: Bool
    public var transportIdentifier: String { "unavailable" }

    public init(sourceLease: MediaTransportSourceLease, wasPrepared: Bool = false) {
        self.sourceLease = sourceLease
        self.wasPrepared = wasPrepared
    }

    public func waitForFinalShutdown() async {
        await sourceLease.waitForFinalShutdown()
    }
}
