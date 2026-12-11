import XCTest
@testable import StremioKit

final class URLBuildingTests: XCTestCase {
    func testStripsManifestSuffix() throws {
        let base = try AddonURL.baseURL(from: "https://v3-cinemeta.strem.io/manifest.json")
        XCTAssertEqual(base.absoluteString, "https://v3-cinemeta.strem.io")
    }

    func testNormalizesStremioSchemeAndAppendsManifest() throws {
        let url = try AddonURL.normalizeManifestURL("stremio://addon.example/path")
        XCTAssertEqual(url.absoluteString, "https://addon.example/path/manifest.json")
    }

    func testRejectsNonHTTPSchemes() {
        XCTAssertThrowsError(try AddonURL.normalizeManifestURL("ftp://addon.example/manifest.json"))
    }

    func testCatalogExtraBeforeJSONStableOrder() throws {
        let url = try AddonURL.resourceURL(
            transportURL: "https://v3-cinemeta.strem.io/manifest.json",
            resource: "catalog",
            type: "movie",
            id: "top",
            extra: ["skip": "100", "genre": "Action"]
        )
        XCTAssertEqual(
            url.absoluteString,
            "https://v3-cinemeta.strem.io/catalog/movie/top/genre=Action&skip=100.json"
        )
    }

    func testKeepsColonsInIDsAndEncodesSearch() throws {
        let url = try AddonURL.resourceURL(
            transportURL: "https://torrentio.example/manifest.json",
            resource: "stream",
            type: "series",
            id: "tt0944947:1:1"
        )
        XCTAssertEqual(
            url.absoluteString,
            "https://torrentio.example/stream/series/tt0944947:1:1.json"
        )

        let kitsu = try AddonURL.resourceURL(
            transportURL: "https://addon.example/manifest.json",
            resource: "meta",
            type: "anime",
            id: "kitsu:1234"
        )
        XCTAssertTrue(kitsu.absoluteString.contains("kitsu:1234"))

        let spaced = try AddonURL.resourceURL(
            transportURL: "https://addon.example/manifest.json",
            resource: "catalog",
            type: "movie",
            id: "top",
            extra: ["search": "spider man"]
        )
        XCTAssertTrue(spaced.absoluteString.contains("search=spider%20man"))
    }
}
