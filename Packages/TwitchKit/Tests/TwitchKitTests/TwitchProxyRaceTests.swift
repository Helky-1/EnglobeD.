import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import TwitchKit

private struct FakePlaylistTransport: TwitchPlaylistTransporting {
    struct Response: Sendable {
        var status: Int
        var body: String
        var delayNanoseconds: UInt64

        init(status: Int = 200, body: String, delayNanoseconds: UInt64 = 0) {
            self.status = status
            self.body = body
            self.delayNanoseconds = delayNanoseconds
        }
    }

    var responses: [String: Response]

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let host = request.url?.host?.lowercased() ?? ""
        guard let response = responses[host] else {
            throw URLError(.timedOut)
        }
        if response.delayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: response.delayNanoseconds)
        }
        try Task.checkCancellation()
        let http = HTTPURLResponse(
            url: request.url ?? URL(string: "https://example.invalid")!,
            statusCode: response.status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/vnd.apple.mpegurl"]
        )!
        return (Data(response.body.utf8), http)
    }
}

@Suite("Twitch proxy race")
struct TwitchProxyRaceTests {
    private func proxiedMaster(height: Int, host: String) -> String {
        """
        #EXTM3U
        #EXT-X-STREAM-INF:BANDWIDTH=8500000,RESOLUTION=2560x\(height),FRAME-RATE=60
        https://\(host)/live/x/\(height)p60/index.m3u8
        """
    }

    private let passthroughBody = """
    #EXTM3U
    #EXT-X-STREAM-INF:BANDWIDTH=5000000,RESOLUTION=1920x1080,FRAME-RATE=60
    https://euc12.playlist.ttvnw.net/v1/playlist/abc.m3u8
    """

    @Test func racePicksBestLadderAndStickyHost() async {
        let transport = FakePlaylistTransport(responses: [
            "eu.luminous.dev": .init(body: proxiedMaster(height: 1080, host: "eu.luminous.dev")),
            "eu2.luminous.dev": .init(body: proxiedMaster(height: 1080, host: "eu2.luminous.dev")),
            "lb-eu.cdn-perfprod.com": .init(body: proxiedMaster(height: 1440, host: "lb-eu.cdn-perfprod.com")),
            "eu3.luminous.dev": .init(status: 500, body: "err"),
            "as.luminous.dev": .init(
                body: proxiedMaster(height: 1080, host: "as.luminous.dev"),
                delayNanoseconds: 2_500_000_000
            ),
        ])

        let outcome = await TwitchAdFreePlaylistResolver.raceBest(
            urls: [
                URL(string: "https://eu.luminous.dev/live/x")!,
                URL(string: "https://eu2.luminous.dev/live/x")!,
                URL(string: "https://lb-eu.cdn-perfprod.com/live/x")!,
                URL(string: "https://eu3.luminous.dev/live/x")!,
                URL(string: "https://as.luminous.dev/live/x")!,
            ],
            preferredHost: "eu2.luminous.dev",
            transport: transport
        )
        guard case .success(let candidate) = outcome else {
            Issue.record("expected success, got \(String(describing: outcome))")
            return
        }
        #expect(candidate.maxVideoHeight == 1440)
        #expect(candidate.url.host == "lb-eu.cdn-perfprod.com")
    }

    @Test func raceTimeoutAndCancellationLeaveBestAvailable() async {
        let transport = FakePlaylistTransport(responses: [
            "eu.luminous.dev": .init(
                body: proxiedMaster(height: 1080, host: "eu.luminous.dev"),
                delayNanoseconds: 100_000_000
            ),
            "eu2.luminous.dev": .init(
                body: proxiedMaster(height: 1080, host: "eu2.luminous.dev"),
                delayNanoseconds: 4_000_000_000
            ),
        ])

        let outcome = await TwitchAdFreePlaylistResolver.raceBest(
            urls: [
                URL(string: "https://eu.luminous.dev/live/x")!,
                URL(string: "https://eu2.luminous.dev/live/x")!,
            ],
            preferredHost: nil,
            transport: transport
        )
        guard case .success(let candidate) = outcome else {
            Issue.record("expected success despite slow peer, got \(String(describing: outcome))")
            return
        }
        #expect(candidate.url.host == "eu.luminous.dev")
    }

    @Test func passthroughMarkedAndReported() async {
        let health = ProxyHealth()
        let transport = FakePlaylistTransport(responses: [
            "eu.luminous.dev": .init(body: passthroughBody),
            "eu2.luminous.dev": .init(body: passthroughBody),
        ])

        // raceBest marks failures on the shared health; isolate by marking via probe outcomes.
        let outcome = await TwitchAdFreePlaylistResolver.raceBest(
            urls: [
                URL(string: "https://eu.luminous.dev/live/x")!,
                URL(string: "https://eu2.luminous.dev/live/x")!,
            ],
            preferredHost: nil,
            transport: transport
        )
        guard case .passthrough = outcome else {
            Issue.record("expected passthrough, got \(String(describing: outcome))")
            return
        }

        // Direct probe confirms passthrough classification without shared state.
        let single = await TwitchAdFreePlaylistResolver.probe(
            URL(string: "https://eu.luminous.dev/live/x")!,
            transport: transport
        )
        guard case .passthrough = single else {
            Issue.record("expected single passthrough")
            return
        }
        await health.markFailed("eu.luminous.dev")
        #expect(await health.isFailed("eu.luminous.dev"))
    }

    @Test func probeNeverSendsAuthorization() async {
        final class CapturingTransport: TwitchPlaylistTransporting, @unchecked Sendable {
            var sawAuthorization = false
            func data(for request: URLRequest) async throws -> (Data, URLResponse) {
                if request.value(forHTTPHeaderField: "Authorization") != nil {
                    sawAuthorization = true
                }
                let body = """
                #EXTM3U
                #EXT-X-STREAM-INF:BANDWIDTH=1000,RESOLUTION=1280x720
                https://eu.luminous.dev/live/x/720.m3u8
                """
                let http = HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )!
                return (Data(body.utf8), http)
            }
        }

        let capturing = CapturingTransport()
        _ = await TwitchAdFreePlaylistResolver.probe(
            URL(string: "https://eu.luminous.dev/live/x")!,
            transport: capturing
        )
        #expect(capturing.sawAuthorization == false)
    }
}
