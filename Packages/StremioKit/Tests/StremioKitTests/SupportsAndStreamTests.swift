import XCTest
@testable import StremioKit

final class SupportsAndStreamTests: XCTestCase {
    func testSupportsPrefersResourceOverrides() throws {
        let manifest = try FixtureSupport.decode(AddonManifest.self, named: "cinemeta-manifest")
        XCTAssertTrue(AddonCapabilities.supports(
            manifest: manifest, resource: "stream", type: "movie", idPrefix: "tt0111161"
        ))
        XCTAssertFalse(AddonCapabilities.supports(
            manifest: manifest, resource: "stream", type: "series", idPrefix: "tt0944947"
        ))
        XCTAssertTrue(AddonCapabilities.supports(
            manifest: manifest, resource: "meta", type: "series", idPrefix: "tt0944947"
        ))
        XCTAssertFalse(AddonCapabilities.supports(
            manifest: manifest, resource: "meta", type: "series", idPrefix: "kitsu:1"
        ))
    }

    func testMissingIdPrefixesAcceptsAllIDs() {
        let manifest = AddonManifest(
            id: "com.example",
            name: "Example",
            version: "1",
            resources: [.name("stream")],
            types: ["movie"],
            idPrefixes: nil
        )
        XCTAssertTrue(AddonCapabilities.supports(
            manifest: manifest, resource: "stream", type: "movie", idPrefix: "anything"
        ))
        XCTAssertFalse(AddonCapabilities.supports(
            manifest: manifest, resource: "stream", type: "series", idPrefix: "anything"
        ))
    }

    func testCatalogsForHomeAndSearch() {
        let home = CatalogDefinition(
            type: "movie",
            id: "top",
            extra: [
                .init(name: "genre"),
                .init(name: "skip"),
            ]
        )
        let searchOnly = CatalogDefinition(
            type: "movie",
            id: "search",
            extra: [.init(name: "search", isRequired: true)]
        )
        let genreRequired = CatalogDefinition(
            type: "movie",
            id: "byGenre",
            extra: [.init(name: "genre", isRequired: true)]
        )
        let manifest = AddonManifest(
            id: "com.example",
            name: "Example",
            version: "1",
            catalogs: [home, searchOnly, genreRequired]
        )
        let forHome = AddonCapabilities.catalogs(forHome: manifest)
        XCTAssertEqual(forHome.map(\.id), ["top", "search"])
        XCTAssertEqual(AddonCapabilities.searchCatalogs(manifest: manifest).map(\.id), ["search"])
        XCTAssertTrue(searchOnly.supportsSearch)
        XCTAssertFalse(searchOnly.requiresExtra)
        XCTAssertTrue(genreRequired.requiresExtra)
    }

    func testStreamClassificationPriority() throws {
        let response = try FixtureSupport.decode(StreamsResponse.self, named: "streams-mixed")
        XCTAssertEqual(StreamPlayability.classify(response.streams[0]), .directHTTP)
        XCTAssertEqual(StreamPlayability.classify(response.streams[1]), .torrent)
        XCTAssertEqual(StreamPlayability.classify(response.streams[2]), .youtube)
        XCTAssertEqual(StreamPlayability.classify(response.streams[3]), .external)
        XCTAssertEqual(StreamPlayability.classify(response.streams[4]), .unsupported)

        // url wins over infoHash when both present.
        let mixed = Stream(
            url: "https://cdn.example.com/a.mp4",
            infoHash: "abc",
            ytId: "yt"
        )
        XCTAssertEqual(StreamPlayability.classify(mixed), .directHTTP)
    }

    func testAutoSelectionPicksFirstDirectHTTPInAddonOrder() {
        let groups = [
            AddonStreams(
                addonID: "a",
                addonName: "A",
                streams: [
                    ResolvedStream(
                        stream: Stream(infoHash: "abc"),
                        playability: .torrent
                    ),
                ]
            ),
            AddonStreams(
                addonID: "b",
                addonName: "B",
                streams: [
                    ResolvedStream(
                        stream: Stream(url: "https://cdn.example.com/b.mp4"),
                        playability: .directHTTP,
                        requestHeaders: ["X-Test": "1"]
                    ),
                ]
            ),
        ]
        let selected = StreamResolver.autoSelection(StreamResolution(groups: groups))
        XCTAssertEqual(selected?.stream.url, "https://cdn.example.com/b.mp4")
        XCTAssertEqual(selected?.requestHeaders["X-Test"], "1")
    }
}
