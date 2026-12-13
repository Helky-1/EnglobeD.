import XCTest
@testable import StremioKit

final class AggregatorTests: XCTestCase {
    func testSearchPartialSuccessWithFailureAndSlowAddon() async throws {
        let catalogOK = try FixtureSupport.data(named: "catalog-skip")
        let manifestA = try makeSearchManifest(id: "addon.a", name: "A")
        let manifestB = try makeSearchManifest(id: "addon.b", name: "B")
        let manifestC = try makeSearchManifest(id: "addon.c", name: "C")

        let transport = FakeTransport(routes: [
            "https://a.example/manifest.json": .init(data: try encode(manifestA)),
            "https://a.example/catalog/movie/search/search=query.json": .init(data: catalogOK),
            "https://b.example/manifest.json": .init(data: try encode(manifestB)),
            "https://b.example/catalog/movie/search/search=query.json": .init(
                statusCode: 500,
                data: Data()
            ),
            "https://c.example/manifest.json": .init(data: try encode(manifestC)),
            "https://c.example/catalog/movie/search/search=query.json": .init(
                data: catalogOK,
                delayNanoseconds: 50_000_000
            ),
        ])

        let addons = [
            AddonDescriptor(transportUrl: "https://a.example/manifest.json", manifest: manifestA),
            AddonDescriptor(transportUrl: "https://b.example/manifest.json", manifest: manifestB),
            AddonDescriptor(transportUrl: "https://c.example/manifest.json", manifest: manifestC),
        ]
        let aggregator = AddonAggregator(
            addons: addons,
            transport: transport,
            cache: AddonCache(),
            maxConcurrent: 6
        )
        let result = await aggregator.search(query: "query", types: ["movie"])
        XCTAssertEqual(result.items.count, 2)
        XCTAssertEqual(result.items.map(\.id), ["tt0111161", "tt0068646"])
        XCTAssertEqual(result.failures.count, 1)
        XCTAssertEqual(result.failures[0].addonID, "addon.b")
    }

    func testDedupKeepsFirstAddonOrder() async throws {
        let catalog = """
        {"metas":[{"id":"tt1","type":"movie","name":"One"},{"id":"tt2","type":"movie","name":"Two"}]}
        """.data(using: .utf8)!
        let catalogAlt = """
        {"metas":[{"id":"tt1","type":"movie","name":"One-Alt"},{"id":"tt3","type":"movie","name":"Three"}]}
        """.data(using: .utf8)!
        let manifestA = try makeSearchManifest(id: "addon.a", name: "A")
        let manifestB = try makeSearchManifest(id: "addon.b", name: "B")
        let transport = FakeTransport(routes: [
            "https://a.example/catalog/movie/search/search=q.json": .init(data: catalog),
            "https://b.example/catalog/movie/search/search=q.json": .init(data: catalogAlt),
        ])
        let aggregator = AddonAggregator(
            addons: [
                AddonDescriptor(transportUrl: "https://a.example/manifest.json", manifest: manifestA),
                AddonDescriptor(transportUrl: "https://b.example/manifest.json", manifest: manifestB),
            ],
            transport: transport
        )
        let result = await aggregator.search(query: "q")
        XCTAssertEqual(result.items.map(\.id), ["tt1", "tt2", "tt3"])
        XCTAssertEqual(result.items[0].name, "One")
    }

    func testCancellationStopsInFlightRequests() async throws {
        let manifest = try makeSearchManifest(id: "addon.slow", name: "Slow")
        let transport = FakeTransport(routes: [
            "https://slow.example/catalog/movie/search/search=q.json": .init(
                data: try FixtureSupport.data(named: "catalog-skip"),
                delayNanoseconds: 2_000_000_000
            ),
        ])
        let aggregator = AddonAggregator(
            addons: [
                AddonDescriptor(transportUrl: "https://slow.example/manifest.json", manifest: manifest),
            ],
            transport: transport
        )
        let task = Task {
            await aggregator.search(query: "q")
        }
        try await Task.sleep(nanoseconds: 20_000_000)
        task.cancel()
        _ = await task.value
        // After cancellation settles, no request should remain active.
        try await Task.sleep(nanoseconds: 50_000_000)
        let active = await transport.currentActiveCount()
        XCTAssertEqual(active, 0)
    }

    private func makeSearchManifest(id: String, name: String) throws -> AddonManifest {
        AddonManifest(
            id: id,
            name: name,
            version: "1",
            resources: [.name("catalog")],
            types: ["movie"],
            catalogs: [
                CatalogDefinition(
                    type: "movie",
                    id: "search",
                    name: "Search",
                    extra: [.init(name: "search", isRequired: false)]
                ),
            ]
        )
    }

    private func encode<T: Encodable>(_ value: T) throws -> Data {
        try StremioJSON.encoder.encode(value)
    }
}
