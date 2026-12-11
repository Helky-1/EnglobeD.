import Foundation
import Testing
@testable import TwitchKit

@Suite("Twitch OAuth header policy")
struct TwitchOAuthHeaderPolicyTests {

    @Test func attachesOnlyToTwitchFirstPartyHosts() {
        let token = "secret-token-value"
        let usher = URL(string: "https://usher.ttvnw.net/api/v2/channel/hls/x.m3u8")!
        let gql = URL(string: "https://gql.twitch.tv/gql")!
        let proxy = URL(string: "https://eu.luminous.dev/live/x")!
        let cloudfront = URL(string: "https://d2e2de1etea730.cloudfront.net/hash_x")!

        #expect(TwitchOAuthHeaderPolicy.shouldAttachAuthorization(to: usher))
        #expect(TwitchOAuthHeaderPolicy.shouldAttachAuthorization(to: gql))
        #expect(TwitchOAuthHeaderPolicy.shouldAttachAuthorization(to: proxy) == false)
        #expect(TwitchOAuthHeaderPolicy.shouldAttachAuthorization(to: cloudfront) == false)

        #expect(TwitchOAuthHeaderPolicy.oauthAuthorizationHeaders(token: token, for: usher)["Authorization"] == "OAuth \(token)")
        #expect(TwitchOAuthHeaderPolicy.oauthAuthorizationHeaders(token: token, for: proxy).isEmpty)
        #expect(TwitchOAuthHeaderPolicy.oauthAuthorizationHeaders(token: token, for: cloudfront).isEmpty)
    }

    @Test func mergingStripsAuthorizationForProxy() {
        let proxy = URL(string: "https://lb-eu.cdn-perfprod.com/live/x")!
        let base = TwitchAdFreePlaylistResolver.streamHeaders.merging(
            ["Authorization": "OAuth leaked"]
        ) { _, new in new }
        let merged = TwitchOAuthHeaderPolicy.mergingPlaybackHeaders(
            base,
            oauthToken: "leaked",
            for: proxy
        )
        #expect(merged["Authorization"] == nil)
        #expect(merged["Referer"] == "https://player.twitch.tv")
    }
}
