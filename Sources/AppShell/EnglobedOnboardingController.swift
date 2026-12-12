import EnglobeDCore
import Foundation
import Observation

/// Device-scoped presentation state for Englobed post–Stremio source setup.
/// Held as a stable `let` on `AppState` so it does not inflate AppState's
/// tracked-mutable Observation surface.
@MainActor
@Observable
public final class EnglobedOnboardingController {
    public private(set) var isPresented = false
    public var state = OnboardingState()

    @ObservationIgnored private let store = OnboardingCompletedStore()
    @ObservationIgnored private var justSignedIn = false

    public init() {}

    public var isCompleted: Bool { store.isCompleted }

    public func migrateIfNeeded(isSignedIn: Bool) {
        guard !justSignedIn else { return }
        _ = store.migrateIfNeeded(isSignedIn: isSignedIn)
    }

    public func noteStremioSignIn() {
        justSignedIn = true
    }

    public func evaluate(isSignedIn: Bool, sessionIsReady: Bool) {
        if !justSignedIn {
            migrateIfNeeded(isSignedIn: isSignedIn)
        }
        guard sessionIsReady else { return }
        let should = OnboardingGate.shouldPresent(
            isSignedIn: isSignedIn,
            completedFlag: store.isCompleted,
            justSignedIn: justSignedIn
        )
        if should, !isPresented {
            state = OnboardingFlow.reset()
            isPresented = true
        }
    }

    public func review() {
        state = OnboardingFlow.reset()
        isPresented = true
    }

    public func complete() {
        store.setCompleted(true)
        justSignedIn = false
        isPresented = false
    }
}
