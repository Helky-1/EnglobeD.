import XCTest
@testable import StremioKit

final class URLBuildingTests: XCTestCase {
    func testStripsManifestSuffix() throws {
        let base = try AddonURLBuilder.addonBaseURL(
            from: "https://v3-cinemeta.strem.io/manifest.json"
        )
        XCTAssertEqual(base.absoluteString, "https://v3-cinemeta.strem.io")
    }

    func testCatalogExtraBeforeJSON() throws {
        let url = try AddonURLBuilder.resourceURL(
            transportURL: "https://v3-cinemeta.strem.io/manifest.json",
            resource: "catalog",
            type: "movie",
            id: "top",
            extra: ["genre": "Action", "skip": "100"]
        )
        XCTAssertEqual(
            url.absoluteString,
            "https://v3-cinemeta.strem.io/catalog/movie/top/genre=Action&skip=100.json"
        )
    }

    func testEncodesSpecialCharactersAndEpisodeIDs() throws {
        let url = try AddonURLBuilder.resourceURL(
            transportURL: "https://torrentio.example/manifest.json",
            resource: "stream",
            type: "series",
            id: "tt0944947:1:1"
        )
        XCTAssertEqual(
            url.absoluteString,
            "https://torrentio.example/stream/series/tt0944947%3A1%3A1.json"
        )

        let spaced = try AddonURLBuilder.resourceURL(
            transportURL: "https://addon.example/manifest.json",
            resource: "catalog",
            type: "movie",
            id: "top",
            extra: ["search": "spider man"]
        )
        XCTAssertTrue(spaced.absoluteString.contains("search=spider%20man"))
    }
}
