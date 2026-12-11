import XCTest
@testable import StremioKit

final class AggregatorTests: XCTestCase {
    func testAggregatesPartialResultsWithFailingAndSlowAddons() async throws {
        let catalogA = try FixtureSupport.data(named: "catalog-skip")
        let catalogB = Data(#"{"metas":[{"id":"tt0111161","type":"movie","name":"Duplicate"},{"id":"tt0133093","type":"movie","name":"The Matrix"}]}"#.utf8)
        let transport = FakeTransport(routes: [
            "https://fast.example/catalog/": .init(data: catalogA),
            "https://slow.example/catalog/": .init(
                data: catalogB,
                delayNanoseconds: 50_000_000
            ),
            "https://fail.example/catalog/": .init(
                statusCode: 500,
                data: Data(#"{"error":"boom"}"#.utf8)
            ),
        ])

        let aggregator = AddonAggregator(transport: transport, maxParallel: 2)
        let result = await aggregator.catalog(
            addons: [
                "https://fast.example/manifest.json",
                "https://fail.example/manifest.json",
                "https://slow.example/manifest.json",
            ],
            type: "movie",
            id: "top",
            extra: ["skip": "100"]
        )

        XCTAssertEqual(result.metas.map(\.id), ["tt0111161", "tt0068646", "tt0133093"])
        XCTAssertEqual(result.failures.count, 1)
        XCTAssertEqual(result.failures[0].transportURL, "https://fail.example/manifest.json")
    }

    func testManifestAndCatalogCacheTTL() async throws {
        let manifest = try FixtureSupport.data(named: "cinemeta-manifest")
        let catalog = try FixtureSupport.data(named: "catalog-skip")
        let transport = FakeTransport(routes: [
            "https://cache.example/manifest.json": .init(data: manifest),
            "https://cache.example/catalog/": .init(data: catalog),
        ])

        let clock = FakeClock(start: Date(timeIntervalSince1970: 1_000))
        let aggregator = AddonAggregator(
            transport: transport,
            manifestTTL: 10,
            catalogTTL: 10,
            clock: { clock.now() }
        )

        _ = try await aggregator.manifest(for: "https://cache.example/manifest.json")
        _ = await aggregator.catalog(
            addons: ["https://cache.example/manifest.json"],
            type: "movie",
            id: "top"
        )
        _ = try await aggregator.manifest(for: "https://cache.example/manifest.json")
        _ = await aggregator.catalog(
            addons: ["https://cache.example/manifest.json"],
            type: "movie",
            id: "top"
        )

        var requests = await transport.recordedRequests()
        XCTAssertEqual(requests.count, 2)

        clock.advance(by: 11)
        _ = try await aggregator.manifest(for: "https://cache.example/manifest.json")
        requests = await transport.recordedRequests()
        XCTAssertEqual(requests.count, 3)
    }

    func testStreamResolverPreservesAddonOrderAndClassifies() async throws {
        let streams = try FixtureSupport.data(named: "streams-mixed")
        let onlyTorrent = Data(#"{"streams":[{"infoHash":"deadbeef","name":"Only torrent"}]}"#.utf8)
        let transport = FakeTransport(routes: [
            "https://first.example/stream/": .init(data: onlyTorrent),
            "https://second.example/stream/": .init(data: streams),
        ])
        let resolver = StreamResolver(transport: transport)
        let resolved = await resolver.resolve(
            addons: [
                "https://first.example/manifest.json",
                "https://second.example/manifest.json",
            ],
            type: "movie",
            id: "tt0111161"
        )
        XCTAssertEqual(resolved.groups.count, 2)
        XCTAssertEqual(resolved.groups[0].transportURL, "https://first.example/manifest.json")
        XCTAssertEqual(resolved.groups[0].streams.first?.playability, .torrent)

        let auto = await resolver.autoSelect(
            addons: [
                "https://first.example/manifest.json",
                "https://second.example/manifest.json",
            ],
            type: "movie",
            id: "tt0111161"
        )
        XCTAssertEqual(auto?.stream.url, "https://cdn.example.com/video.m3u8")
        XCTAssertEqual(auto?.playability, .directHTTP)
    }

    func testCancellationPropagates() async throws {
        let catalog = try FixtureSupport.data(named: "catalog-skip")
        let transport = FakeTransport(routes: [
            "https://slow.example/catalog/": .init(
                data: catalog,
                delayNanoseconds: 500_000_000
            ),
        ])
        let client = AddonClient(
            transportURL: "https://slow.example/manifest.json",
            transport: transport
        )
        let task = Task {
            try await client.catalog(type: "movie", id: "top")
        }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Expected cancellation")
        } catch is CancellationError {
            // URLSession/Task may surface CancellationError directly.
        } catch let error as StremioError {
            XCTAssertEqual(error, .cancelled)
        }
    }
}

final class FakeClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date

    init(start: Date) {
        current = start
    }

    func now() -> Date {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    func advance(by seconds: TimeInterval) {
        lock.lock()
        defer { lock.unlock() }
        current = current.addingTimeInterval(seconds)
    }
}
