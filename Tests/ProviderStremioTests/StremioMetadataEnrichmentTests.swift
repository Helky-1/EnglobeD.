import CoreModels
import XCTest
@testable import ProviderStremio

final class StremioMetadataEnrichmentTests: XCTestCase {
    func testSeedsIMDbProviderID() {
        var item = MediaItem(id: "tt0111161", title: "Shawshank", kind: .movie)
        StremioMetadataEnrichment.seedingProviderIDs(on: &item)
        XCTAssertEqual(
            item.providerIDs[ProviderIDNamespace.imdb.canonicalKey],
            "tt0111161"
        )
        XCTAssertEqual(StremioMetadataEnrichment.imdbID(for: item), "tt0111161")
    }

    func testIgnoresNonIMDbIds() {
        var item = MediaItem(id: "kitsu:123", title: "Other", kind: .series)
        StremioMetadataEnrichment.seedingProviderIDs(on: &item)
        XCTAssertNil(item.providerIDs[ProviderIDNamespace.imdb.canonicalKey])
    }
}
