import Foundation
import Testing
@testable import TwitchKit

@Suite("Twitch log redaction")
struct TwitchLogRedactorTests {

    @Test func redactsSigTokenAndAuthorization() {
        let raw = "GET https://usher.ttvnw.net/x.m3u8?sig=abc123&token=secrettoken&allow_source=true Authorization: OAuth oauth-secret-value"
        let redacted = TwitchLogRedactor.redact(raw)
        #expect(redacted.contains("sig=<redacted>"))
        #expect(redacted.contains("token=<redacted>"))
        #expect(redacted.contains("<redacted>"))
        #expect(!redacted.contains("abc123"))
        #expect(!redacted.contains("secrettoken"))
        #expect(!redacted.contains("oauth-secret-value"))
    }

    @Test func redactsURLHelper() {
        let url = URL(string: "https://usher.ttvnw.net/api/v2/channel/hls/x.m3u8?sig=deadbeef&token=plain")!
        let text = TwitchLogRedactor.redactURL(url)
        #expect(!text.contains("deadbeef"))
        #expect(!text.contains("plain"))
        #expect(text.contains("sig=<redacted>"))
    }
}
