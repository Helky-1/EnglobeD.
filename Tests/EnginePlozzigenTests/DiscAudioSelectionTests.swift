#if canImport(AetherEngine) && canImport(UIKit)
import AetherEngine
@testable import EnginePlozzigen
import XCTest

@MainActor
final class DiscAudioSelectionTests: XCTestCase {
    /// Englobed leaves disc / MPEG-TS PID audio selection unimplemented.
    func testDiscAudioTrackIDIsUnavailableWithoutMPEGTSPID() {
        let tracks = [
            TrackInfo(id: 1, name: "Fixture", codec: "truehd", language: "eng", isDefault: false),
            TrackInfo(id: 2, name: "Fixture", codec: "ac3", language: "eng", isDefault: false),
        ]
        XCTAssertNil(PlozzigenVideoEngine.discAudioTrackID(
            pid: 0x1100, tracks: tracks, activeTrackID: 1
        ))
        XCTAssertNil(PlozzigenVideoEngine.discAudioTrackID(
            pid: 0x1101, tracks: tracks, activeTrackID: nil
        ))
    }
}
#endif
