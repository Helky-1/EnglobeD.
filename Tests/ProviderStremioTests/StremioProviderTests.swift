import CoreModels
import Foundation
import StremioKit
import XCTest
@testable import ProviderStremio

final class StremioProviderTests: XCTestCase {
    func testLibrariesMapsAddonCatalogs() async throws {
        let transport = FakeStremioTransport()
        let addons = try makeAddonsPayload(searchable: false)
        await transport.setHandler(for: "addonCollectionGet", data: addons)
        await transport.setHandler(
            for: "https://v3-cinemeta.strem.io/manifest.json",
            data: try FakeStremioTransport.fixture("cinemeta-manifest")
        )
        let provider = try makeProvider(transport: transport)
        let libraries = try await provider.libraries()
        XCTAssertEqual(libraries.count, 2)
        XCTAssertTrue(libraries.contains { $0.title.contains("Top Movies") })
        XCTAssertTrue(libraries.contains { $0.title.contains("Top Series") })
    }

    func testHomeRowPageUsesSkip() async throws {
        let transport = FakeStremioTransport()
        await transport.setHandler(for: "addonCollectionGet", data: try makeAddonsPayload(searchable: false))
        await transport.setHandler(
            for: "https://v3-cinemeta.strem.io/manifest.json",
            data: try FakeStremioTransport.fixture("cinemeta-manifest")
        )
        await transport.setHandler(
            for: "/catalog/movie/top",
            data: try FakeStremioTransport.fixture("catalog-skip")
        )
        let provider = try makeProvider(transport: transport)
        let libraries = try await provider.libraries()
        let movieLibrary = try XCTUnwrap(libraries.first { $0.title.contains("Movies") })
        let page = try await provider.homeRowPage(
            .latest(libraryIDs: [movieLibrary.id]),
            startIndex: 0,
            limit: 10
        )
        XCTAssertFalse(page.items.isEmpty)
        XCTAssertEqual(page.items.first?.id, "tt0111161")
    }

    func testSearchMergesAndDedupes() async throws {
        let transport = FakeStremioTransport()
        await transport.setHandler(for: "addonCollectionGet", data: try makeAddonsPayload(searchable: true))
        let catalog = """
        {"metas":[{"id":"tt1","type":"movie","name":"One"},{"id":"tt2","type":"movie","name":"Two"}]}
        """.data(using: .utf8)!
        await transport.setHandler(for: "/catalog/movie/top", data: catalog)
        let provider = try makeProvider(transport: transport)
        let results = try await provider.search(query: "one", limit: 20)
        XCTAssertEqual(results.map(\.id), ["tt1", "tt2"])
    }

    func testContinueWatchingIncludesInProgress() async throws {
        let transport = FakeStremioTransport()
        await transport.setHandler(for: "addonCollectionGet", data: try makeAddonsPayload(searchable: false))
        let library = """
        {"result":[{
          "_id":"tt0993846",
          "name":"The Wolf of Wall Street",
          "type":"movie",
          "removed":false,
          "temp":false,
          "state":{"timeOffset":120000,"duration":1000000,"flaggedWatched":0,"timesWatched":0}
        }]}
        """.data(using: .utf8)!
        await transport.setHandler(for: "datastoreGet", data: library)
        let provider = try makeProvider(transport: transport)
        let items = try await provider.continueWatching(limit: 10)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.id, "tt0993846")
        XCTAssertNotNil(items.first?.resumePosition)
    }

    func testPlaybackInfoBuildsHTTPRequestWithHeaders() async throws {
        let transport = FakeStremioTransport()
        await transport.setHandler(for: "addonCollectionGet", data: try makeAddonsPayload(searchable: false))
        await transport.setHandler(
            for: "/meta/movie/",
            data: """
            {"meta":{"id":"tt0111161","type":"movie","name":"Shawshank","videos":[]}}
            """.data(using: .utf8)!
        )
        await transport.setHandler(
            for: "/stream/movie/",
            data: try FakeStremioTransport.fixture("streams-mixed")
        )
        let provider = try makeProvider(transport: transport)
        let request = try await provider.playbackInfo(for: "tt0111161")
        XCTAssertEqual(request.streamURL?.absoluteString, "https://cdn.example.com/video.m3u8")
        XCTAssertEqual(request.httpHeaders["User-Agent"], "StremioKit/1.0")
        XCTAssertEqual(request.sourceProvider, .stremio)
        XCTAssertFalse(request.subtitleTracks.isEmpty)
    }

    func testTrailersEmptyAndFlags() throws {
        let provider = try makeProvider(transport: FakeStremioTransport())
        XCTAssertTrue(provider.playbackInventoryRequiresEnrichment)
        XCTAssertFalse(provider.searchesOnDevice)
        XCTAssertEqual(provider.kind, .stremio)
    }

    // MARK: - Helpers

    private func makeProvider(transport: FakeStremioTransport) throws -> StremioProvider {
        let session = UserSession(
            server: MediaServer(
                id: "stremio-user",
                name: "Stremio",
                baseURL: StremioProvider.accountServerURL,
                provider: .stremio
            ),
            userID: "stremio-user",
            userName: "user@example.com",
            deviceID: "device",
            accessToken: "auth-key-test"
        )
        let context = ProviderResolutionContext(
            session: session,
            accountID: "account-1",
            credentialRevision: CredentialRevision()
        )
        return try StremioProvider(context: context, transport: transport)
    }

    private func makeAddonsPayload(searchable: Bool) throws -> Data {
        let searchExtra = searchable
            ? """,{"name":"search","isRequired":false}"""
            : ""
        let json = """
        {"result":{"addons":[{
          "transportUrl":"https://v3-cinemeta.strem.io/manifest.json",
          "transportName":"http",
          "manifest":{
            "id":"com.linvo.cinemeta",
            "version":"3.0.13",
            "name":"Cinemeta",
            "resources":["catalog","meta","stream"],
            "types":["movie","series"],
            "idPrefixes":["tt"],
            "catalogs":[
              {"type":"movie","id":"top","name":"Top Movies","extra":[{"name":"skip","isRequired":false}\(searchExtra)]},
              {"type":"series","id":"top","name":"Top Series","extra":[{"name":"skip","isRequired":false}]}
            ],
            "behaviorHints":{"configurationRequired":false}
          }
        }],"lastModified":"2024-01-01T00:00:00.000Z"}}
        """
        return Data(json.utf8)
    }
}
