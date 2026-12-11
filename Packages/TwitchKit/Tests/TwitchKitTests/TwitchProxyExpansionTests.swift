import Foundation
import Testing
@testable import TwitchKit

@Suite("Twitch proxy URL expansion")
struct TwitchProxyExpansionTests {

    @Test func dollarBraceAndBracketPlaceholders() throws {
        for template in [
            "https://eu.luminous.dev/live/$channel",
            "https://eu.luminous.dev/live/{channel}",
            "https://eu.luminous.dev/live/[channel]",
        ] {
            let url = try #require(TwitchProxyConfig.expandCustomTemplate(template, channel: "GoTaGa"))
            #expect(url.path.hasSuffix("/gotaga"))
            let map = queryMap(url)
            #expect(map["allow_source"] == "true")
            #expect(map["supported_codecs"] == "av1,h265,h264")
        }
    }

    @Test func baseWithoutPlaceholderAppendsLiveLogin() throws {
        let url = try #require(TwitchProxyConfig.expandCustomTemplate(
            "https://eu.luminous.dev/live",
            channel: "xqc"
        ))
        #expect(url.path.hasSuffix("/xqc"))
        #expect(queryMap(url)["fast_bread"] == "true")
    }

    @Test func doesNotDuplicateExistingQueryItems() throws {
        let url = try #require(TwitchProxyConfig.expandCustomTemplate(
            "https://eu.luminous.dev/live/$channel?fast_bread=false&supported_codecs=h264",
            channel: "a"
        ))
        let map = queryMap(url)
        #expect(map["fast_bread"] == "false")
        #expect(map["supported_codecs"] == "h264")
        #expect(map["allow_source"] == "true")
    }

    @Test func rejectsTwitchHostAsCustomProxy() {
        #expect(TwitchProxyConfig.expandCustomTemplate(
            "https://usher.ttvnw.net/api/v2/channel/hls/$channel.m3u8",
            channel: "x"
        ) == nil)
        #expect(TwitchProxyConfig.expandCustomTemplate(
            "https://gql.twitch.tv/live/$channel",
            channel: "x"
        ) == nil)
    }

    private func queryMap(_ url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }
}
