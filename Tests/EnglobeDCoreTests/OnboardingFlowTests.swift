import XCTest
@testable import EnglobeDCore

final class OnboardingFlowTests: XCTestCase {

    // MARK: - Navigation

    func testStartsOnWelcome() {
        let state = OnboardingState()
        XCTAssertEqual(state.step, .welcome)
        XCTAssertFalse(state.isFinished)
        XCTAssertFalse(state.canGoBack)
    }

    func testNextAdvancesThroughAllSteps() {
        var state = OnboardingState()
        state = OnboardingFlow.next(state)
        XCTAssertEqual(state.step, .addons)
        state = OnboardingFlow.next(state)
        XCTAssertEqual(state.step, .iptv)
        state = OnboardingFlow.next(state)
        XCTAssertEqual(state.step, .twitch)
        state = OnboardingFlow.next(state)
        XCTAssertEqual(state.step, .done)
        let stuck = OnboardingFlow.next(state)
        XCTAssertEqual(stuck.step, .done)
    }

    func testPreviousDoesNotGoBeforeWelcome() {
        var state = OnboardingState()
        state = OnboardingFlow.previous(state)
        XCTAssertEqual(state.step, .welcome)
        XCTAssertFalse(state.canGoBack)
    }

    func testPreviousFromAddonsReturnsToWelcome() {
        var state = OnboardingState(step: .addons)
        XCTAssertTrue(state.canGoBack)
        state = OnboardingFlow.previous(state)
        XCTAssertEqual(state.step, .welcome)
    }

    func testMarkDoneAdvancesAndRecordsStatus() {
        var state = OnboardingState()
        state = OnboardingFlow.markDone(state, .welcome)
        XCTAssertEqual(state.status(for: .welcome), .done)
        XCTAssertEqual(state.step, .addons)
    }

    func testMarkDoneOnDoneSetsFinished() {
        var state = OnboardingState(step: .done)
        state = OnboardingFlow.markDone(state, .done)
        XCTAssertTrue(state.isFinished)
        XCTAssertEqual(state.status(for: .done), .done)
    }

    func testSkipOptionalMarksSkippedAndAdvances() {
        var state = OnboardingState(step: .iptv)
        state = OnboardingFlow.skip(state, .iptv)
        XCTAssertEqual(state.status(for: .iptv), .skipped)
        XCTAssertEqual(state.step, .twitch)
    }

    func testSkipTwitchReachesDone() {
        var state = OnboardingState(step: .twitch)
        state = OnboardingFlow.skip(state, .twitch)
        XCTAssertEqual(state.status(for: .twitch), .skipped)
        XCTAssertEqual(state.step, .done)
    }

    func testSkipDoesNotApplyToDoneOrWelcome() {
        var state = OnboardingState(step: .welcome)
        state = OnboardingFlow.skip(state, .welcome)
        XCTAssertEqual(state.step, .welcome)
        XCTAssertEqual(state.status(for: .welcome), .pending)

        state = OnboardingState(step: .done)
        state = OnboardingFlow.skip(state, .done)
        XCTAssertEqual(state.step, .done)
        XCTAssertEqual(state.status(for: .done), .pending)
    }

    func testReturningKeepsPriorStatus() {
        var state = OnboardingState(step: .iptv)
        state = OnboardingFlow.markDone(state, .iptv)
        XCTAssertEqual(state.status(for: .iptv), .done)
        XCTAssertEqual(state.step, .twitch)
        state = OnboardingFlow.previous(state)
        XCTAssertEqual(state.step, .iptv)
        XCTAssertEqual(state.status(for: .iptv), .done)
    }

    func testSummaryListsConfiguredAndSkippedSteps() {
        var state = OnboardingState()
        state = OnboardingFlow.markDone(state, .welcome)
        state = OnboardingFlow.markDone(state, .addons)
        state = OnboardingFlow.skip(state, .iptv)
        state = OnboardingFlow.skip(state, .twitch)
        let summary = state.summary
        XCTAssertEqual(summary.map(\.step), [.welcome, .addons, .iptv, .twitch])
        XCTAssertEqual(summary.map(\.status), [.done, .done, .skipped, .skipped])
    }

    func testDoneIsAlwaysReachableViaSkips() {
        var state = OnboardingState()
        state = OnboardingFlow.markDone(state, .welcome)
        state = OnboardingFlow.markDone(state, .addons)
        state = OnboardingFlow.skip(state, .iptv)
        state = OnboardingFlow.skip(state, .twitch)
        XCTAssertEqual(state.step, .done)
        XCTAssertFalse(state.isFinished)
        state = OnboardingFlow.markDone(state, .done)
        XCTAssertTrue(state.isFinished)
    }

    func testJumpToSkippedStepForConfigure() {
        var state = OnboardingState(step: .done)
        state.statusByStep[.iptv] = .skipped
        state = OnboardingFlow.jump(to: .iptv, in: state)
        XCTAssertEqual(state.step, .iptv)
        XCTAssertEqual(state.status(for: .iptv), .skipped)
        XCTAssertFalse(state.isFinished)
    }

    func testResetClearsProgress() {
        var state = OnboardingState(step: .twitch, isFinished: true)
        state.statusByStep[.welcome] = .done
        state = OnboardingFlow.reset()
        XCTAssertEqual(state.step, .welcome)
        XCTAssertFalse(state.isFinished)
        XCTAssertEqual(state.status(for: .welcome), .pending)
    }

    // MARK: - Gate / migration

    func testGateBlocksWhenCompleted() {
        XCTAssertFalse(
            OnboardingGate.shouldPresent(isSignedIn: true, completedFlag: true, justSignedIn: true)
        )
    }

    func testGateBlocksAlreadySignedInWithoutJustSignedIn() {
        // Migration path: signed in at launch, flag still false until written.
        XCTAssertFalse(
            OnboardingGate.shouldPresent(isSignedIn: false, completedFlag: false, justSignedIn: false)
        )
        XCTAssertFalse(
            OnboardingGate.shouldPresent(isSignedIn: true, completedFlag: false, justSignedIn: false)
        )
    }

    func testGatePresentsAfterFreshSignIn() {
        XCTAssertTrue(
            OnboardingGate.shouldPresent(isSignedIn: true, completedFlag: false, justSignedIn: true)
        )
    }

    func testGateIgnoresJustSignedInWhenSignedOut() {
        XCTAssertFalse(
            OnboardingGate.shouldPresent(isSignedIn: false, completedFlag: false, justSignedIn: true)
        )
    }

    func testCompletedStoreMigrationWritesFlagForExistingUser() {
        let suiteName = "englobeD.onboarding.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = OnboardingCompletedStore(defaults: defaults)
        XCTAssertFalse(store.hasStoredValue)
        XCTAssertFalse(store.isCompleted)
        XCTAssertTrue(store.migrateIfNeeded(isSignedIn: true))
        XCTAssertTrue(store.hasStoredValue)
        XCTAssertTrue(store.isCompleted)
        XCTAssertFalse(
            OnboardingGate.shouldPresent(
                isSignedIn: true,
                completedFlag: store.isCompleted,
                justSignedIn: false
            )
        )
    }

    func testCompletedStoreMigrationNoOpWhenSignedOut() {
        let suiteName = "englobeD.onboarding.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = OnboardingCompletedStore(defaults: defaults)
        XCTAssertFalse(store.migrateIfNeeded(isSignedIn: false))
        XCTAssertFalse(store.hasStoredValue)
    }

    func testCompletedStoreDoesNotRemigrate() {
        let suiteName = "englobeD.onboarding.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = OnboardingCompletedStore(defaults: defaults)
        store.setCompleted(false)
        XCTAssertFalse(store.migrateIfNeeded(isSignedIn: true))
        XCTAssertTrue(store.hasStoredValue)
        XCTAssertFalse(store.isCompleted)
    }
}
