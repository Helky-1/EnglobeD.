import XCTest

/// Disc menu / MPEG-TS PID audio selection is out of Englobed scope (tvOS
/// sideload: Stremio + IPTV + Twitch only). Former Plozz hosted coverage lived
/// here; keep an empty suite so the host target still links cleanly.
@MainActor
final class DiscMenuSelectionHostedTests: XCTestCase {
    func testDiscMenuSelectionIsOutOfEnglobedScope() {
        XCTAssertTrue(true)
    }
}
