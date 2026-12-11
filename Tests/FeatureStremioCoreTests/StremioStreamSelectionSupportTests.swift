import StremioKit
import XCTest
@testable import FeatureStremioCore

final class StremioStreamSelectionSupportTests: XCTestCase {
    func testBlocksNonHTTPStreams() {
        let torrent = ResolvedStream(
            stream: Stream(infoHash: "abc", name: "Torrent"),
            playability: .torrent
        )
        let http = ResolvedStream(
            stream: Stream(url: "https://cdn.example.com/a.m3u8", name: "HTTP"),
            playability: .directHTTP
        )
        let groups = [
            AddonStreams(addonID: "a", addonName: "Addon", streams: [torrent, http])
        ]
        let versions = StremioStreamSelectionSupport.versions(from: groups)
        XCTAssertEqual(versions.count, 2)
        XCTAssertNotNil(versions[0].selectionBlockReason)
        XCTAssertNil(versions[1].selectionBlockReason)
        XCTAssertEqual(
            StremioStreamSelectionSupport.autoSelection(in: groups)?.stream.url,
            "https://cdn.example.com/a.m3u8"
        )
    }

    func testAutomaticFailoverAllowsOneRetry() {
        let first = ResolvedStream(
            stream: Stream(url: "https://cdn.example.com/1.m3u8"),
            playability: .directHTTP
        )
        let second = ResolvedStream(
            stream: Stream(url: "https://cdn.example.com/2.m3u8"),
            playability: .directHTTP
        )
        let groups = [AddonStreams(addonID: "a", addonName: "A", streams: [first, second])]
        let next = StremioStreamSelectionSupport.nextAutomaticCandidate(
            after: StremioStreamSelectionSupport.streamIdentity(first),
            groups: groups,
            attemptsAlready: 0
        )
        XCTAssertEqual(next?.stream.url, "https://cdn.example.com/2.m3u8")
        let blocked = StremioStreamSelectionSupport.nextAutomaticCandidate(
            after: StremioStreamSelectionSupport.streamIdentity(first),
            groups: groups,
            attemptsAlready: 1
        )
        XCTAssertNil(blocked)
    }
}
