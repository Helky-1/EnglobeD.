import Foundation
import TwitchKit
@testable import FeatureTwitchCore

final class FakeTwitchBrowsingClient: TwitchBrowsingClient, @unchecked Sendable {
    var configured = true
    var linked = false
    var reauth = false
    var displayName: String? = "Demo"
    var deviceCodes: [TwitchDeviceCode] = []
    var finishErrors: [Error] = []
    var following: [TwitchStreamDTO] = []
    var recommended: [TwitchStreamDTO] = []
    var trending: [TwitchStreamDTO] = []
    var games: [TwitchGameDTO] = []
    var categoryStreams: [TwitchStreamDTO] = []
    var searchResults: [TwitchStreamDTO] = []
    var playbackOffer: TwitchPlaybackOffer?
    var playbackError: Error?
    private(set) var resolveCalls = 0
    private let lock = NSLock()

    var isConfigured: Bool { get async { configured } }
    var isLinked: Bool { get async { linked } }
    var needsReauthentication: Bool { get async { reauth } }
    var linkedDisplayName: String? { get async { displayName } }

    func bootstrap() async {}

    func beginDeviceCode() async throws -> TwitchDeviceCode {
        if !deviceCodes.isEmpty {
            return deviceCodes.removeFirst()
        }
        return try JSONDecoder().decode(
            TwitchDeviceCode.self,
            from: Data("""
            {"device_code":"d","user_code":"ABCD","verification_uri":"https://www.twitch.tv/activate","expires_in":120,"interval":1}
            """.utf8)
        )
    }

    func finishDeviceCode(_ code: TwitchDeviceCode) async throws -> TwitchTokens {
        if !finishErrors.isEmpty {
            throw finishErrors.removeFirst()
        }
        linked = true
        return TwitchTokens(
            accessToken: "access",
            refreshToken: "refresh",
            scopes: ["user:read:follows"],
            expiresAt: Date().addingTimeInterval(3600),
            userID: "1",
            login: "demo",
            displayName: displayName
        )
    }

    func unlink() async throws {
        linked = false
    }

    func followingLive(limit: Int) async throws -> [TwitchStreamDTO] {
        Array(following.prefix(limit))
    }

    func recommendedLive(limit: Int) async throws -> [TwitchStreamDTO] {
        Array(recommended.prefix(limit))
    }

    func trending(limit: Int) async throws -> [TwitchStreamDTO] {
        Array(trending.prefix(limit))
    }

    func categories(limit: Int) async throws -> [TwitchGameDTO] {
        Array(games.prefix(limit))
    }

    func streams(inGame gameID: String, limit: Int) async throws -> [TwitchStreamDTO] {
        _ = gameID
        return Array(categoryStreams.prefix(limit))
    }

    func search(query: String, limit: Int, liveOnly: Bool) async throws -> [TwitchStreamDTO] {
        _ = query
        _ = liveOnly
        return Array(searchResults.prefix(limit))
    }

    func resolvePlayback(
        login: String,
        adProtection: TwitchAdProtectionMode,
        customProxyTemplate: String?
    ) async throws -> TwitchPlaybackOffer {
        _ = login
        _ = adProtection
        _ = customProxyTemplate
        lock.lock(); defer { lock.unlock() }
        resolveCalls += 1
        if let playbackError { throw playbackError }
        if let playbackOffer { return playbackOffer }
        throw TwitchError.notFound
    }
}

enum TwitchTestFixtures {
    static func stream(
        id: String = "1",
        login: String = "demo",
        name: String = "Demo",
        title: String = "Playing",
        viewers: Int = 42,
        game: String? = "Just Chatting"
    ) -> TwitchStreamDTO {
        TwitchStreamDTO(
            id: id,
            userID: id,
            userLogin: login,
            userName: name,
            gameName: game,
            title: title,
            viewerCount: viewers,
            language: "en",
            thumbnailURL: "https://example.com/{width}x{height}.jpg"
        )
    }

    static func game(id: String = "g1", name: String = "Just Chatting") -> TwitchGameDTO {
        try! JSONDecoder().decode(
            TwitchGameDTO.self,
            from: Data("""
            {"id":"\(id)","name":"\(name)","box_art_url":"https://example.com/{width}x{height}.jpg"}
            """.utf8)
        )
    }

    static func offer(
        delivery: TwitchPlaybackDelivery = .communityProxy,
        includeAudio: Bool = true
    ) -> TwitchPlaybackOffer {
        let master = URL(string: "https://proxy.example/live/demo.m3u8")!
        var qualities = [
            TwitchStreamQuality(
                id: "1080p60",
                label: "1080p60",
                height: 1080,
                playlistURL: URL(string: "https://proxy.example/1080.m3u8")!
            ),
            TwitchStreamQuality(
                id: "720p60",
                label: "720p60",
                height: 720,
                playlistURL: URL(string: "https://proxy.example/720.m3u8")!
            ),
            TwitchStreamQuality(
                id: "chunked",
                label: "1080p60 (source)",
                height: 1080,
                playlistURL: URL(string: "https://proxy.example/source.m3u8")!,
                isSource: true
            ),
        ]
        if includeAudio {
            qualities.append(
                TwitchStreamQuality(
                    id: "audio_only",
                    label: "Audio Only",
                    playlistURL: URL(string: "https://proxy.example/audio.m3u8")!,
                    isAudioOnly: true
                )
            )
        }
        return TwitchPlaybackOffer(
            masterURL: master,
            qualities: qualities,
            delivery: delivery,
            httpHeaders: ["User-Agent": "test"]
        )
    }
}
