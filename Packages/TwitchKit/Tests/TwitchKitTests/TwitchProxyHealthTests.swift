import Foundation
import Testing
@testable import TwitchKit

@Suite("Twitch proxy health TTL")
struct TwitchProxyHealthTests {

    @Test func failureTTLExpiresWithInjectedClock() async {
        final class ClockBox: @unchecked Sendable {
            var now = Date(timeIntervalSince1970: 1_700_000_000)
        }
        let box = ClockBox()
        let health = ProxyHealth(clock: { box.now })

        await health.markFailed("eu.luminous.dev")
        #expect(await health.isFailed("eu.luminous.dev"))

        box.now = box.now.addingTimeInterval(ProxyHealth.failureTTL - 1)
        #expect(await health.isFailed("eu.luminous.dev"))

        box.now = box.now.addingTimeInterval(2)
        #expect(await health.isFailed("eu.luminous.dev") == false)
    }

    @Test func rememberSuccessClearsFailureAndStickyStore() async {
        let store = MemoryKeyValueStore()
        let health = ProxyHealth()

        await health.markFailed("eu.luminous.dev")
        #expect(await health.isFailed("eu.luminous.dev"))

        await TwitchProxyConfig.rememberValidProxyHost(
            from: URL(string: "https://eu.luminous.dev/live/x")!,
            maxVideoHeight: 1440,
            latencySeconds: 0.2,
            store: store,
            health: health
        )
        #expect(await health.isFailed("eu.luminous.dev") == false)
        #expect(store.string(forKey: TwitchProxyConfig.lastValidProxyHostKey) == "eu.luminous.dev")

        let diagnostics = await TwitchProxyDiagnostics.builtinHosts(health: health)
        let eu = diagnostics.first { $0.host == "eu.luminous.dev" }
        #expect(eu?.lastMaxVideoHeight == 1440)
        #expect(eu?.lastLatencySeconds == 0.2)
        if case .recentlyValid = eu?.status {
            // ok
        } else {
            Issue.record("expected recentlyValid status")
        }
    }

    @Test func stickyHostSortedFirstAmongCandidates() async {
        let store = MemoryKeyValueStore(values: [
            TwitchProxyConfig.lastValidProxyHostKey: "lb-na.cdn-perfprod.com",
        ])
        let health = ProxyHealth()
        let urls = await TwitchProxyConfig.builtinCandidateURLs(
            for: "x",
            store: store,
            health: health
        )
        #expect(urls.first?.host == "lb-na.cdn-perfprod.com")
    }
}
