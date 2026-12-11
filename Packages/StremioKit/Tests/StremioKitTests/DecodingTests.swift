import XCTest
@testable import StremioKit

final class DecodingTests: XCTestCase {
    func testCinemetaManifestDecodesPolymorphicResourcesAndIgnoresUnknownFields() throws {
        let manifest = try FixtureSupport.decode(AddonManifest.self, named: "cinemeta-manifest")
        XCTAssertEqual(manifest.id, "com.linvo.cinemeta")
        XCTAssertEqual(manifest.name, "Cinemeta")
        XCTAssertEqual(manifest.version, "3.0.13")
        XCTAssertEqual(manifest.types, ["movie", "series"])
        XCTAssertEqual(manifest.idPrefixes, ["tt"])
        XCTAssertEqual(manifest.resources.count, 3)
        XCTAssertEqual(manifest.resources[0], .name("catalog"))
        XCTAssertEqual(manifest.resources[1], .name("meta"))
        XCTAssertEqual(
            manifest.resources[2],
            .detailed(.init(name: "stream", types: ["movie"], idPrefixes: ["tt"]))
        )
        XCTAssertEqual(manifest.catalogs.count, 2)
        XCTAssertEqual(manifest.catalogs[0].extra.count, 2)
        XCTAssertEqual(manifest.catalogs[0].extra[0].options, ["Action", "Comedy"])
        XCTAssertEqual(manifest.catalogs[1].extra.map(\.name), ["genre", "skip"])
        XCTAssertFalse(manifest.behaviorHints.configurable)
    }

    func testCatalogLossyArraySkipsInvalidElements() throws {
        let catalog = try FixtureSupport.decode(CatalogResponse.self, named: "catalog-skip")
        XCTAssertEqual(catalog.metas.count, 2)
        XCTAssertEqual(catalog.metas[0].id, "tt0111161")
        XCTAssertEqual(catalog.metas[1].id, "tt0068646")
        XCTAssertEqual(catalog.metas[1].imdbRating, "9.2")
    }

    func testSeriesMetaDecodesVideosAndSkipsInvalidOnes() throws {
        let response = try FixtureSupport.decode(MetaResponse.self, named: "series-meta")
        let meta = response.meta
        XCTAssertEqual(meta.id, "tt0944947")
        XCTAssertEqual(meta.videos.count, 2)
        XCTAssertEqual(meta.videos[0].id, "tt0944947:1:1")
        XCTAssertEqual(meta.videos[0].season, 1)
        XCTAssertEqual(meta.videos[0].episode, 1)
        XCTAssertEqual(meta.videos[1].title, "The Kingsroad")
        XCTAssertEqual(meta.cast.count, 2)
        XCTAssertEqual(meta.director, ["David Benioff"])
        XCTAssertEqual(meta.trailers.count, 1)
        XCTAssertEqual(meta.trailers[0].ytId, "KPLWWIOCOOQ")
        XCTAssertEqual(meta.links.count, 1)
    }

    func testStreamsMixedSourcesAndLossyInvalidEntries() throws {
        let response = try FixtureSupport.decode(StreamsResponse.self, named: "streams-mixed")
        XCTAssertEqual(response.streams.count, 5)
        XCTAssertEqual(response.streams[0].url, "https://cdn.example.com/video.m3u8")
        XCTAssertEqual(
            response.streams[0].behaviorHints.proxyHeaders?.request["User-Agent"],
            "StremioKit/1.0"
        )
        XCTAssertEqual(response.streams[1].infoHash?.isEmpty, false)
        XCTAssertEqual(response.streams[2].ytId, "dQw4w9WgXcQ")
        XCTAssertEqual(response.streams[3].externalUrl, "https://external.example.com/watch")
        XCTAssertNil(response.streams[4].url)
    }

    func testLibraryItemsLossyDecode() throws {
        struct Envelope: Decodable {
            let result: LossyArray<LibraryItem>
        }
        let envelope = try FixtureSupport.decode(Envelope.self, named: "library-items")
        XCTAssertEqual(envelope.result.elements.count, 1)
        let item = try XCTUnwrap(envelope.result.elements.first)
        XCTAssertEqual(item.id, "tt0111161")
        XCTAssertEqual(item.state.timeOffset, 5000)
        XCTAssertEqual(item.state.videoId, "tt0111161")
    }

    func testTruncatedJSONFailsDecoding() throws {
        let data = try FixtureSupport.data(named: "truncated")
        XCTAssertThrowsError(try StremioJSON.decoder.decode(StremioSession.self, from: data))
    }
}
