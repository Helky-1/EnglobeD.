import Foundation
import Testing
@testable import TwitchKit

@Suite("Twitch chat parsing")
struct TwitchChatClientTests {

    @Test func parsesEmoteTagsIntoSegments() throws {
        // Indices IRC = positions UTF-16 dans le message : Kappa=0-4, PogChamp=6-13.
        let line = #"@badge-info=;badges=;color=#FF0000;display-name=Alice;emotes=25:0-4/1902:6-13;id=1;mod=0;room-id=1;subscriber=0;tmi-sent-ts=1;turbo=0;user-id=1;user-type= :alice!alice@alice.tmi.twitch.tv PRIVMSG #channel :Kappa PogChamp hello"#
        let message = try #require(TwitchChatLineParser.parsePRIVMSG(line))
        #expect(message.username == "Alice")
        #expect(message.colorHex == "#FF0000")
        let emotes = message.segments.compactMap { segment -> String? in
            if case .emote(let name, _) = segment { return name }
            return nil
        }
        #expect(emotes.contains("Kappa"))
        #expect(emotes.contains("PogChamp"))
    }

    @Test func parseBatchCapsIndependentOfUIBuffer() {
        var lines = ""
        for i in 0..<250 {
            lines += ":u!u@u.tmi.twitch.tv PRIVMSG #c :msg\(i)\r\n"
        }
        let batch = TwitchChatLineParser.parseBatch(lines, catalog: [:])
        #expect(batch.messages.count == 250)
    }

    @Test @MainActor
    func disconnectIsIdempotent() {
        let client = TwitchChatClient()
        client.disconnect()
        client.disconnect()
        #expect(client.isConnected == false)
        #expect(client.messages.isEmpty)
        #expect(client.channel == nil)
    }

    @Test func maxBufferedMessagesConstant() {
        #expect(TwitchChatClient.maxBufferedMessages == 200)
        #expect(TwitchChatClient.publishIntervalNanoseconds == 200_000_000)
    }
}
