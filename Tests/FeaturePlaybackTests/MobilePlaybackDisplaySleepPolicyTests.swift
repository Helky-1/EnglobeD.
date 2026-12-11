import XCTest
@testable import CoreUI
@testable import FeaturePlayback

final class MobilePlaybackDisplaySleepPolicyTests: XCTestCase {
    func testOnlyVisibleForegroundPlaybackPreventsSleep() {
        for playbackActive in [false, true] {
            for isVisible in [false, true] {
                for sceneIsActive in [false, true] {
                    XCTAssertEqual(MobilePlaybackDisplaySleepPolicy.shouldStayAwake(
                        playbackActive: playbackActive,
                        isVisible: isVisible,
                        sceneIsActive: sceneIsActive
                    ), playbackActive && isVisible && sceneIsActive)
                }
            }
        }
    }

    func testBackgroundContinuationDoesNotKeepThePhoneScreenAwake() {
        XCTAssertFalse(MobilePlaybackDisplaySleepPolicy.shouldStayAwake(
            playbackActive: true, isVisible: true, sceneIsActive: false
        ), "PiP, AirPlay, and background audio may continue without a foreground wake assertion")
    }

    #if canImport(UIKit)
    @MainActor
    func testOutgoingPlayerAndLateTeardownCannotReleaseIncomingPlayersLease() async {
        var wakeRequests: [Bool] = []
        let group = DisplayWakeGroup { wakeRequests.append($0) }
        var outgoing: DisplayWakeLease? = DisplayWakeLease(group: group)
        let incoming = DisplayWakeLease(group: group)
        outgoing?.keepAwake(true)
        incoming.keepAwake(true)
        outgoing?.keepAwake(MobilePlaybackDisplaySleepPolicy.shouldStayAwake(
            playbackActive: true, isVisible: false, sceneIsActive: true
        ))
        outgoing = nil
        for _ in 0..<100 where wakeRequests.count < 4 { await Task.yield() }
        XCTAssertGreaterThanOrEqual(wakeRequests.count, 4)
        XCTAssertFalse(wakeRequests.contains(false))
        incoming.allowSleep()
        XCTAssertEqual(wakeRequests.last, false)
    }
    #endif

}

