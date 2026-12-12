import CoreModels
import StremioKit
import XCTest
@testable import ProviderStremio

final class StremioMappingTests: XCTestCase {
    func testMetaPreviewMapsToMediaItem() throws {
        let data = try FakeStremioTransport.fixture("catalog-skip")
        let metas = try StremioJSON.decoder.decode(CatalogResponse.self, from: data).metas
        let first = try XCTUnwrap(metas.first)
        let item = StremioMapping.item(from: first, libraryID: "lib", accountID: "acc")
        XCTAssertEqual(item.id, first.id)
        XCTAssertEqual(item.title, first.name)
        XCTAssertEqual(item.sourceAccountID, "acc")
        XCTAssertEqual(item.libraryID, "lib")
        if first.id.hasPrefix("tt") {
            XCTAssertEqual(
                item.providerIDs[ProviderIDNamespace.imdb.canonicalKey],
                StremioMapping.imdbID(from: first.id)
            )
        }
    }

    func testSeriesSeasonsFromVideos() throws {
        let data = try FakeStremioTransport.fixture("series-meta")
        let detail = try StremioJSON.decoder.decode(MetaResponse.self, from: data).meta
        let seasons = Set(detail.videos.compactMap(\.season)).sorted()
        XCTAssertEqual(seasons, [1])
        let seasonItems = seasons.map {
            StremioMapping.seasonItem(seriesID: detail.id, seriesTitle: detail.name, season: $0, accountID: "a")
        }
        XCTAssertEqual(seasonItems.first?.kind, .season)
        let episodes = detail.videos.filter { $0.season == 1 }
        XCTAssertEqual(episodes.count, 2)
        let mapped = episodes.map {
            StremioMapping.episodeItem(from: $0, seriesID: detail.id, seriesTitle: detail.name, accountID: "a")
        }
        XCTAssertEqual(mapped.first?.kind, .episode)
        XCTAssertEqual(mapped.first?.seriesID, detail.id)
        XCTAssertEqual(mapped.map(\.episodeNumber), [1, 2])
    }

    func testStreamClassificationBlocksTorrentYouTubeExternal() throws {
        let data = try FakeStremioTransport.fixture("streams-mixed")
        let streams = try StremioJSON.decoder.decode(StreamsResponse.self, from: data).streams
        let versions = streams.enumerated().map { index, stream in
            StremioMapping.version(
                from: ClassifiedStream(stream: stream, playability: stream.playabilityClass),
                addonName: "TestAddon",
                index: index
            )
        }
        XCTAssertGreaterThanOrEqual(versions.count, 4)
        XCTAssertNil(versions[0].selectionBlockReason)
        XCTAssertTrue(versions[0].isSelectableInPicker)
        XCTAssertEqual(versions[1].selectionBlockReason, "Torrent streams are not supported")
        XCTAssertEqual(versions[2].selectionBlockReason, "YouTube streams are not supported")
        XCTAssertEqual(versions[3].selectionBlockReason, "External links are not supported")
        XCTAssertFalse(versions[1].isSelectableInPicker)
        XCTAssertTrue(versions[0].name?.contains("TestAddon") == true)
        XCTAssertEqual(versions[0].fileName, nil)
    }

    func testContinueWatchingProgressFilter() throws {
        let data = try FakeStremioTransport.fixture("library-items")
        let items = try StremioJSON.decoder.decode(LossyArray<StremioKit.LibraryItem>.self, from: data).elements
        let resumable = items.filter {
            !$0.removed
                && $0.state.timeOffset > 0
                && (StremioMapping.progress(offsetMillis: $0.state.timeOffset, durationMillis: $0.state.duration) ?? 0) < 0.95
        }
        XCTAssertFalse(resumable.isEmpty)
        let mapped = StremioMapping.item(from: try XCTUnwrap(resumable.first), accountID: "a")
        XCTAssertLessThan(mapped.playedPercentage ?? 1, 0.95)
    }

    func testSearchDedupeByID() {
        let a = MetaPreview(id: "tt1", type: "movie", name: "One")
        let b = MetaPreview(id: "tt1", type: "movie", name: "One Dup")
        let c = MetaPreview(id: "tt2", type: "movie", name: "Two")
        var seen = Set<String>()
        var results: [MediaItem] = []
        for meta in [a, b, c] where seen.insert(meta.id).inserted {
            results.append(StremioMapping.item(from: meta))
        }
        XCTAssertEqual(results.map(\.id), ["tt1", "tt2"])
    }

    func testSubtitleTracksNormalizeLanguage() {
        let tracks = StremioMapping.subtitleTracks(from: [
            SubtitleItem(id: "1", url: "https://cdn.example.com/en.vtt", lang: "eng"),
            SubtitleItem(id: "2", url: "not-a-url", lang: "fra"),
        ])
        XCTAssertEqual(tracks.count, 1)
        XCTAssertEqual(tracks[0].language, LanguageMatch.normalized("eng"))
        XCTAssertEqual(tracks[0].deliverySource?.immediateURL?.absoluteString, "https://cdn.example.com/en.vtt")
        XCTAssertTrue(tracks[0].isExternal)
    }

    func testSeasonZeroSpecialsOrderedLast() {
        let videos = [
            Video(id: "tt1:0:1", season: 0, episode: 1),
            Video(id: "tt1:1:1", season: 1, episode: 1),
            Video(id: "tt1:2:1", season: 2, episode: 1),
        ]
        XCTAssertEqual(StremioMapping.orderedSeasonNumbers(from: videos), [1, 2, 0])
        let special = StremioMapping.seasonItem(seriesID: "tt1", seriesTitle: "Show", season: 0, accountID: nil)
        XCTAssertEqual(special.title, "Specials")
    }

    func testFutureEpisodeNotPlayable() {
        let future = Date().addingTimeInterval(86_400)
        let video = Video(id: "tt1:1:9", title: "Soon", season: 1, episode: 9, released: future)
        let item = StremioMapping.episodeItem(from: video, seriesID: "tt1", seriesTitle: "Show", accountID: nil)
        XCTAssertFalse(item.locallyValidatedPlayableSource)
        XCTAssertFalse(item.isPlayed)
        XCTAssertNotNil(item.scheduledAirDate)
    }

    func testLegacyCatalogIDStillParses() {
        let legacy = "https://addon.example/manifest.json\u{1f}movie\u{1f}top"
        let parsed = StremioCatalogID(rawValue: legacy)
        XCTAssertEqual(parsed?.type, "movie")
        XCTAssertEqual(parsed?.catalogID, "top")
        XCTAssertTrue(parsed?.rawValue.contains("|") == true)
    }
}
