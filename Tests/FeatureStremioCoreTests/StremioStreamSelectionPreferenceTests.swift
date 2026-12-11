import CoreModels
import XCTest
@testable import FeatureStremioCore

final class StremioStreamSelectionPreferenceTests: XCTestCase {
    func testMapsPlaybackModes() {
        XCTAssertEqual(
            StremioStreamSelectionPreference(versionSelectionMode: nil),
            .manual
        )
        XCTAssertEqual(
            StremioStreamSelectionPreference(versionSelectionMode: .askEveryTime),
            .manual
        )
        XCTAssertEqual(
            StremioStreamSelectionPreference(versionSelectionMode: .serverOrder),
            .automatic
        )
        XCTAssertEqual(
            StremioStreamSelectionPreference.manual.versionSelectionMode,
            .askEveryTime
        )
        XCTAssertEqual(
            StremioStreamSelectionPreference.automatic.versionSelectionMode,
            .serverOrder
        )
    }

    func testSessionPhaseFlags() {
        let user = StremioUser(id: "u1", email: "a@b.c")
        XCTAssertTrue(StremioSessionPhase.signedIn(user).isUsableForBrowsing)
        XCTAssertTrue(StremioSessionPhase.sessionExpired.isUsableForBrowsing)
        XCTAssertTrue(StremioSessionPhase.sessionExpired.showsReconnectBanner)
        XCTAssertFalse(StremioSessionPhase.signedOut.isUsableForBrowsing)
        XCTAssertFalse(StremioSessionPhase.signingIn.showsReconnectBanner)
    }
}
