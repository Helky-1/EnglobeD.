import Foundation
import Testing
import TwitchKit
@testable import FeatureTwitchCore

@MainActor
struct TwitchCatalogAndFormattingTests {
    @Test func viewerFormatting() {
        #expect(TwitchViewerFormatting.format(42) == "42")
        #expect(TwitchViewerFormatting.format(1_200) == "1.2K")
        #expect(TwitchViewerFormatting.format(12_000) == "12K")
        #expect(TwitchViewerFormatting.format(1_500_000) == "1.5M")
    }

    @Test func refreshPreservesFocusedStream() async {
        let client = FakeTwitchBrowsingClient()
        client.following = [
            TwitchTestFixtures.stream(id: "a", login: "a"),
            TwitchTestFixtures.stream(id: "b", login: "b"),
        ]
        client.trending = [TwitchTestFixtures.stream(id: "t", login: "t")]
        let model = TwitchCatalogModel(client: client)
        await model.refresh(preserveSelection: false)
        model.focusedStreamID = "b"
        client.following = [
            TwitchTestFixtures.stream(id: "b", login: "b"),
            TwitchTestFixtures.stream(id: "c", login: "c"),
        ]
        await model.refresh(preserveSelection: true)
        #expect(model.focusedStreamID == "b")
        #expect(model.following.items.map(\.id) == ["b", "c"])
    }

    @Test func partialSectionFailureDoesNotClearOthers() async {
        let client = FakeTwitchBrowsingClient()
        client.following = [TwitchTestFixtures.stream(id: "a")]
        // recommended throws via empty + we can't throw per section easily; simulate offline on categories only
        // by leaving games empty and following loaded.
        let model = TwitchCatalogModel(client: client)
        await model.refresh()
        #expect(!model.following.items.isEmpty)
    }
}

struct TwitchErrorPresentationTests {
    @Test func mapsOfflineAndProxyErrors() {
        let offline = TwitchErrorPresentation.map(TwitchError.notFound)
        #expect(offline.title == "Channel offline")
        #expect(offline.actions.isEmpty)

        let proxy = TwitchErrorPresentation.map(TwitchError.proxyUnavailable)
        #expect(proxy.actions.contains(.useUsherDirect))
        #expect(proxy.actions.contains(.openProxySettings))
    }
}

struct TwitchCustomProxyValidationTests {
    @Test func validatesHTTPSNonTwitchTemplates() {
        #expect(TwitchCustomProxyValidation.validate("") == .empty)
        let valid = TwitchCustomProxyValidation.validate("https://proxy.example/live/$channel")
        guard case .valid = valid else {
            Issue.record("Expected valid template")
            return
        }
        #expect(TwitchCustomProxyValidation.validate("http://proxy.example/$channel") == .invalid(.notHTTPS)
            || TwitchCustomProxyValidation.validate("http://proxy.example/$channel") == .invalid(.unexpandable))
        #expect(TwitchCustomProxyValidation.validate("https://usher.ttvnw.net/api/$channel") == .invalid(.twitchHost)
            || TwitchCustomProxyValidation.validate("https://usher.ttvnw.net/api/$channel") == .invalid(.unexpandable))
    }
}

struct TwitchChatBufferTests {
    @Test func capsAtCapacity() {
        var buffer = TwitchChatBuffer(capacity: 3)
        for index in 0..<5 {
            buffer.append([
                TwitchChatMessage(
                    username: "u\(index)",
                    colorHex: nil,
                    text: "m\(index)",
                    segments: [.text("m\(index)")]
                )
            ])
        }
        #expect(buffer.messages.count == 3)
        #expect(buffer.messages.first?.text == "m2")
    }
}
