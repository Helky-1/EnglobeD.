import XCTest
@testable import StremioKit

final class SupportsAndStreamTests: XCTestCase {
    func testSupportsUsesResourceOverrides() throws {
        let manifest = try FixtureSupport.decode(AddonManifest.self, named: "cinemeta-manifest")

        XCTAssertTrue(
            AddonClient.supports(manifest: manifest, resource: "catalog", type: "movie", idPrefix: "tt")
        )
        XCTAssertTrue(
            AddonClient.supports(manifest: manifest, resource: "meta", type: "series", idPrefix: "tt011")
        )
        // stream resource overrides types to movie only
        XCTAssertTrue(
            AddonClient.supports(manifest: manifest, resource: "stream", type: "movie", idPrefix: "tt")
        )
        XCTAssertFalse(
            AddonClient.supports(manifest: manifest, resource: "stream", type: "series", idPrefix: "tt")
        )
        XCTAssertFalse(
            AddonClient.supports(manifest: manifest, resource: "subtitles", type: "movie", idPrefix: "tt")
        )
    }

    func testPlayabilityClassification() throws {
        let response = try FixtureSupport.decode(StreamsResponse.self, named: "streams-mixed")
        let classes = response.streams.map(\.playabilityClass)
        XCTAssertEqual(classes[0], .directHTTP)
        XCTAssertEqual(classes[1], .torrent)
        XCTAssertEqual(classes[2], .youtube)
        XCTAssertEqual(classes[3], .external)
        XCTAssertEqual(classes[4], .unsupported)

        XCTAssertTrue(classes[0].isPlayable)
        XCTAssertFalse(classes[1].isPlayable)

        let headers = response.streams[0].playerRequestHeaders
        XCTAssertEqual(headers["Referer"], "https://example.com")
    }

    func testAutoSelectIsFirstDirectHTTPInAddonOrder() {
        let groups = [
            AddonStreamGroup(
                transportURL: "https://a.example/manifest.json",
                streams: [
                    ClassifiedStream(
                        stream: Stream(infoHash: "abc"),
                        playability: .torrent
                    ),
                    ClassifiedStream(
                        stream: Stream(url: "https://a.example/a.mp4"),
                        playability: .directHTTP
                    ),
                ]
            ),
            AddonStreamGroup(
                transportURL: "https://b.example/manifest.json",
                streams: [
                    ClassifiedStream(
                        stream: Stream(url: "https://b.example/b.mp4"),
                        playability: .directHTTP
                    ),
                ]
            ),
        ]
        let selected = StreamResolver.firstPlayable(in: groups)
        XCTAssertEqual(selected?.stream.url, "https://a.example/a.mp4")
    }
}
