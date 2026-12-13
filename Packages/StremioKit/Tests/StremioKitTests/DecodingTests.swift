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

    func testConfigurationRequiredManifest() throws {
        let manifest = try FixtureSupport.decode(AddonManifest.self, named: "manifest-config-required")
        XCTAssertTrue(manifest.behaviorHints.configurationRequired)
        XCTAssertTrue(manifest.behaviorHints.configurable)
        XCTAssertTrue(manifest.behaviorHints.p2p)
    }

    func testCatalogLossyArraySkipsInvalidElementsAndCountsThem() throws {
        let catalog = try FixtureSupport.decode(CatalogResponse.self, named: "catalog-skip")
        XCTAssertEqual(catalog.metas.count, 2)
        XCTAssertEqual(catalog.skippedCount, 1)
        XCTAssertEqual(catalog.metas[0].id, "tt0111161")
        XCTAssertEqual(catalog.metas[1].id, "tt0068646")
        XCTAssertEqual(catalog.metas[1].imdbRating, "9.2")
    }

    func testSeriesMetaDecodesVideosAndSkipsInvalidOnes() throws {
        let response = try FixtureSupport.decode(MetaResponse.self, named: "series-meta")
        let meta = response.meta
        XCTAssertEqual(meta.id, "tt0944947")
        XCTAssertEqual(meta.videos.count, 2)
        XCTAssertEqual(meta.videosSkipped, 1)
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

    func testSeriesSpecialSeasonAndFlexibleNumbers() throws {
        let response = try FixtureSupport.decode(MetaResponse.self, named: "series-meta-specials")
        XCTAssertEqual(response.meta.videos.count, 3)
        XCTAssertEqual(response.meta.videosSkipped, 1)
        XCTAssertEqual(response.meta.videos[0].season, 0)
        XCTAssertEqual(response.meta.videos[0].episode, 1)
        XCTAssertEqual(response.meta.videos[1].season, 1)
        XCTAssertEqual(response.meta.videos[1].episode, 1)
        XCTAssertNotNil(response.meta.videos[0].released)
    }

    func testMovieMetaFlexibleRatingAndInvalidDateIsNil() throws {
        let response = try FixtureSupport.decode(MetaResponse.self, named: "movie-meta")
        XCTAssertEqual(response.meta.imdbRating, "9.3")
        XCTAssertEqual(response.meta.year, "1994")
        XCTAssertEqual(response.meta.director, ["Frank Darabont"])
        XCTAssertEqual(response.meta.behaviorHints?.defaultVideoId, "tt0111161")
    }

    func testStreamsMixedSourcesAndLossyInvalidEntries() throws {
        let response = try FixtureSupport.decode(StreamsResponse.self, named: "streams-mixed")
        XCTAssertEqual(response.streams.count, 5)
        XCTAssertEqual(response.skippedCount, 1)
        XCTAssertEqual(response.streams[0].url, "https://cdn.example.com/video.m3u8")
        XCTAssertEqual(
            response.streams[0].behaviorHints.proxyHeaders?.request?["User-Agent"],
            "StremioKit/1.0"
        )
        XCTAssertEqual(response.streams[1].infoHash?.isEmpty, false)
        XCTAssertEqual(response.streams[1].fileIdx, 0)
        XCTAssertEqual(response.streams[2].ytId, "dQw4w9WgXcQ")
        XCTAssertEqual(response.streams[3].externalUrl, "https://external.example.com/watch")
        XCTAssertNil(response.streams[4].url)
    }

    func testLibraryItemRoundTripPreservesUnknownFields() throws {
        // Qualify StremioKit.LibraryItem: Xcode 27 / macOS SDK also exposes
        // DeveloperToolsSupport.LibraryItem into XCTest targets.
        let original = try FixtureSupport.decode(StremioKit.LibraryItem.self, named: "library-item-unknown")
        XCTAssertEqual(original.id, "tt0111161")
        XCTAssertEqual(original.state.timeOffset, 5000)
        XCTAssertEqual(original.state.duration, 8500000)
        XCTAssertEqual(original.state.videoId, "tt0111161")
        XCTAssertEqual(original.extras["anotherUnknown"], .string("keep-me"))
        if case .object(let nested)? = original.extras["customFutureField"] {
            XCTAssertEqual(nested["nested"], .bool(true))
        } else {
            XCTFail("Expected object extra")
        }

        let encoded = try StremioJSON.encoder.encode(original)
        let roundTrip = try StremioJSON.decoder.decode(StremioKit.LibraryItem.self, from: encoded)
        XCTAssertEqual(roundTrip.extras["anotherUnknown"], .string("keep-me"))
        XCTAssertEqual(roundTrip.extras["customFutureField"], original.extras["customFutureField"])
        XCTAssertEqual(roundTrip.state.timeOffset, 5000)
    }

    func testLibraryItemsLossyDecode() throws {
        struct Envelope: Decodable {
            let result: LossyArray<StremioKit.LibraryItem>
        }
        let envelope = try FixtureSupport.decode(Envelope.self, named: "library-items")
        XCTAssertEqual(envelope.result.elements.count, 1)
        XCTAssertEqual(envelope.result.skippedCount, 1)
        let item = try XCTUnwrap(envelope.result.elements.first)
        XCTAssertEqual(item.id, "tt0111161")
        XCTAssertEqual(item.state.timeOffset, 5000)
        XCTAssertEqual(item.state.videoId, "tt0111161")
    }

    func testTruncatedJSONFailsDecoding() throws {
        let data = try FixtureSupport.data(named: "truncated")
        XCTAssertThrowsError(try StremioJSON.decoder.decode(StremioSession.self, from: data))
    }

    func testInvalidISO8601DateReturnsNil() {
        XCTAssertNil(StremioDates.parseISO8601("not-a-date"))
        XCTAssertNotNil(StremioDates.parseISO8601("2024-06-01T12:00:00Z"))
        XCTAssertNotNil(StremioDates.parseISO8601("2024-06-01T12:00:00.123Z"))
    }
}
