import CoreModels
import StremioKit
import XCTest
@testable import ProviderStremio

final class StremioSubtitleMappingTests: XCTestCase {
    func testDedupesLanguageURLAndPrefersProfileOrder() {
        let tracks = StremioMapping.subtitleTracks(
            from: [
                SubtitleItem(id: "1", url: "https://cdn.example.com/en.vtt", lang: "eng"),
                SubtitleItem(id: "2", url: "https://cdn.example.com/en.vtt", lang: "eng"),
                SubtitleItem(id: "3", url: "https://cdn.example.com/fr.vtt", lang: "fra"),
            ],
            addonName: "Subs",
            preferredLanguages: ["fra", "eng"]
        )
        XCTAssertEqual(tracks.count, 2)
        XCTAssertEqual(tracks.first?.language, LanguageMatch.normalized("fra"))
        XCTAssertTrue(tracks[0].displayTitle?.contains("Subs") == true)
    }
}
