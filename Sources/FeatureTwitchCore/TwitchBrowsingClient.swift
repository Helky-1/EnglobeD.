import Foundation
import TwitchKit

/// Seam testable au-dessus de `TwitchService` (browse + auth + resolve).
public protocol TwitchBrowsingClient: Sendable {
    var isConfigured: Bool { get async }
    var isLinked: Bool { get async }
    var needsReauthentication: Bool { get async }
    var linkedDisplayName: String? { get async }

    func bootstrap() async
    func beginDeviceCode() async throws -> TwitchDeviceCode
    func finishDeviceCode(_ code: TwitchDeviceCode) async throws -> TwitchTokens
    func unlink() async throws

    func followingLive(limit: Int) async throws -> [TwitchStreamDTO]
    func recommendedLive(limit: Int) async throws -> [TwitchStreamDTO]
    func trending(limit: Int) async throws -> [TwitchStreamDTO]
    func categories(limit: Int) async throws -> [TwitchGameDTO]
    func streams(inGame gameID: String, limit: Int) async throws -> [TwitchStreamDTO]
    func search(query: String, limit: Int, liveOnly: Bool) async throws -> [TwitchStreamDTO]

    func resolvePlayback(
        login: String,
        adProtection: TwitchAdProtectionMode,
        customProxyTemplate: String?
    ) async throws -> TwitchPlaybackOffer
}

/// Adaptateur production vers l’actor `TwitchService` + resolve avec gabarit proxy.
public struct LiveTwitchBrowsingClient: TwitchBrowsingClient {
    private let service: TwitchService
    private let tokens: TwitchTokenManager

    public init(
        service: TwitchService = .shared,
        tokens: TwitchTokenManager = .shared
    ) {
        self.service = service
        self.tokens = tokens
    }

    public var isConfigured: Bool { get async { await service.isConfigured } }
    public var isLinked: Bool { get async { await service.isLinked } }
    public var needsReauthentication: Bool { get async { await service.needsReauthentication } }
    public var linkedDisplayName: String? { get async { await service.linkedDisplayName } }

    public func bootstrap() async { await service.bootstrap() }

    public func beginDeviceCode() async throws -> TwitchDeviceCode {
        try await service.beginDeviceCode()
    }

    public func finishDeviceCode(_ code: TwitchDeviceCode) async throws -> TwitchTokens {
        try await service.finishDeviceCode(code)
    }

    public func unlink() async throws {
        try await service.unlink()
    }

    public func followingLive(limit: Int) async throws -> [TwitchStreamDTO] {
        try await service.followingLive(limit: limit)
    }

    public func recommendedLive(limit: Int) async throws -> [TwitchStreamDTO] {
        try await service.recommendedLive(limit: limit)
    }

    public func trending(limit: Int) async throws -> [TwitchStreamDTO] {
        try await service.trending(limit: limit)
    }

    public func categories(limit: Int) async throws -> [TwitchGameDTO] {
        try await service.categories(limit: limit)
    }

    public func streams(inGame gameID: String, limit: Int) async throws -> [TwitchStreamDTO] {
        try await service.streams(inGame: gameID, limit: limit)
    }

    public func search(query: String, limit: Int, liveOnly: Bool) async throws -> [TwitchStreamDTO] {
        try await service.search(query: query, limit: limit, liveOnly: liveOnly)
    }

    public func resolvePlayback(
        login: String,
        adProtection: TwitchAdProtectionMode,
        customProxyTemplate: String?
    ) async throws -> TwitchPlaybackOffer {
        let trimmed = customProxyTemplate?.trimmingCharacters(in: .whitespacesAndNewlines)
        let template = (trimmed?.isEmpty == false) ? trimmed : nil
        let oauth = tokens.isLinked ? try? await tokens.accessToken(forceRefresh: false) : nil
        return try await TwitchStreamResolver(customTemplate: template).resolvePlayback(
            channelLogin: login,
            oauthToken: oauth,
            adProtection: adProtection
        )
    }
}
