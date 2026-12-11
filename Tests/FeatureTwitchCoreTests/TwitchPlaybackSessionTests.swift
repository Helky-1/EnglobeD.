import Foundation
import Testing
import TwitchKit
@testable import FeatureTwitchCore

@MainActor
struct TwitchPlaybackSessionTests {
    @Test func qualityAndAudioOnlyRoundTrip() async throws {
        let client = FakeTwitchBrowsingClient()
        client.playbackOffer = TwitchTestFixtures.offer()
        let stream = TwitchStreamCardModel(stream: TwitchTestFixtures.stream())
        let settings = TwitchSettings(defaultQuality: TwitchQualityPreference.auto.storageValue)
        let session = TwitchPlaybackSessionModel(stream: stream, settings: settings, client: client)
        session.start()
        try await waitUntil(timeout: 2) {
            if case .ready = session.phase { return true }
            return false
        }
        #expect(session.selectedQualityID == TwitchStreamQuality.auto.id)

        session.selectQuality(id: "720p60")
        #expect(session.selectedQualityID == "720p60")
        #expect(session.isAudioOnly == false)

        session.enableAudioOnly()
        #expect(session.isAudioOnly)
        #expect(session.selectedQualityID == "audio_only")

        session.restoreVideo()
        #expect(session.isAudioOnly == false)
        #expect(session.selectedQualityID == "720p60")
    }

    @Test func cancelDuringResolveCleansUp() async throws {
        let client = FakeTwitchBrowsingClient()
        client.playbackOffer = TwitchTestFixtures.offer()
        let session = TwitchPlaybackSessionModel(
            stream: TwitchStreamCardModel(stream: TwitchTestFixtures.stream()),
            client: client
        )
        session.start()
        session.cancel()
        #expect(session.phase == .idle)
        #expect(session.playbackURL == nil)
        #expect(session.isPlayerAudible)
    }

    @Test func mapsNotFoundFailure() async throws {
        let client = FakeTwitchBrowsingClient()
        client.playbackError = TwitchError.notFound
        let session = TwitchPlaybackSessionModel(
            stream: TwitchStreamCardModel(stream: TwitchTestFixtures.stream()),
            client: client
        )
        session.start()
        try await waitUntil(timeout: 2) {
            if case .failed = session.phase { return true }
            return false
        }
        if case .failed(let presentation) = session.phase {
            #expect(presentation.title == "Channel offline")
        } else {
            Issue.record("Expected failed phase")
        }
    }
}
