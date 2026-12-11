import Foundation
import Testing
import TwitchKit
@testable import FeatureTwitchCore

@MainActor
struct TwitchLinkSessionTests {
    @Test func notConfiguredBootstrap() async {
        let client = FakeTwitchBrowsingClient()
        client.configured = false
        let model = TwitchLinkSessionModel(client: client)
        await model.bootstrap()
        #expect(model.phase == .notConfigured)
    }

    @Test func linkedBootstrap() async {
        let client = FakeTwitchBrowsingClient()
        client.linked = true
        client.displayName = "Helky"
        let model = TwitchLinkSessionModel(client: client)
        await model.bootstrap()
        #expect(model.phase == .connected(displayName: "Helky"))
    }

    @Test func deviceCodeExpires() async throws {
        let client = FakeTwitchBrowsingClient()
        client.finishErrors = [TwitchError.expired]
        let model = TwitchLinkSessionModel(client: client)
        await model.bootstrap()
        model.start()
        try await waitUntil(timeout: 2) {
            if case .expired = model.phase { return true }
            return false
        }
        #expect(model.phase == .expired)
    }
}

@MainActor
func waitUntil(timeout: TimeInterval, _ predicate: @escaping () -> Bool) async throws {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
        if predicate() { return }
        try await Task.sleep(nanoseconds: 20_000_000)
    }
    Issue.record("Timed out waiting for condition")
}
