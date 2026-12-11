import Foundation
import Testing
@testable import TwitchKit

@Suite("Twitch recommended live ranking")
struct TwitchRecommendedLiveTests {

    @Test func seedsPreferFollowedGamesThenTop() {
        let followed = [
            stream(userID: "1", gameID: "g1", language: "fr", viewers: 10),
            stream(userID: "2", gameID: "g1", language: "fr", viewers: 20),
            stream(userID: "3", gameID: "g2", language: "en", viewers: 5),
        ]
        let seeds = TwitchRecommendedLive.seedGameIDs(
            from: followed,
            topGameIDs: ["g9", "g1", "g8"],
            maxCount: 4
        )
        #expect(seeds.first == "g1")
        #expect(seeds.contains("g2"))
        #expect(seeds.contains("g9"))
        #expect(seeds.contains("g8"))
        #expect(!seeds.contains(where: { $0 == "g1" && seeds.firstIndex(of: $0) != seeds.firstIndex(of: "g1") }))
    }

    @Test func rankPrefersLanguageThenViewersAndExcludes() {
        let candidates = [
            stream(userID: "a", gameID: "g", language: "en", viewers: 100),
            stream(userID: "b", gameID: "g", language: "fr", viewers: 50),
            stream(userID: "c", gameID: "g", language: "fr", viewers: 80),
            stream(userID: "skip", gameID: "g", language: "fr", viewers: 999),
        ]
        let ranked = TwitchRecommendedLive.rank(
            candidates: candidates,
            excludeUserIDs: ["skip"],
            preferredLanguages: ["fr"],
            limit: 2
        )
        #expect(ranked.map(\.userID) == ["c", "b"])
    }

    private func stream(
        userID: String,
        gameID: String,
        language: String,
        viewers: Int
    ) -> TwitchStreamDTO {
        TwitchStreamDTO(
            id: userID,
            userID: userID,
            userLogin: userID,
            userName: userID,
            gameID: gameID,
            title: "t",
            viewerCount: viewers,
            language: language
        )
    }
}
