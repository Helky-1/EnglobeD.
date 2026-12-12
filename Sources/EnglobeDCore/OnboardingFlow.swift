import Foundation

/// Ordered steps of the post–Stremio-sign-in Englobed source setup.
///
/// Lives in `EnglobeDCore` (not `FeatureAuthCore`) so the name does not collide
/// with the legacy Plozz account-setup `OnboardingStep` used by
/// `SessionStateMachine`.
public enum OnboardingStep: String, CaseIterable, Sendable, Equatable {
    case welcome
    case addons
    case iptv
    case twitch
    case done
}

public enum OnboardingStatus: String, Sendable, Equatable {
    case pending
    case done
    case skipped
}

/// Pure, UI-free snapshot of the Englobed source-setup wizard.
public struct OnboardingState: Equatable, Sendable {
    public var step: OnboardingStep
    public var statusByStep: [OnboardingStep: OnboardingStatus]
    public var isFinished: Bool

    public init(
        step: OnboardingStep = .welcome,
        statusByStep: [OnboardingStep: OnboardingStatus] = [:],
        isFinished: Bool = false
    ) {
        self.step = step
        var statuses = statusByStep
        for candidate in OnboardingStep.allCases where statuses[candidate] == nil {
            statuses[candidate] = .pending
        }
        self.statusByStep = statuses
        self.isFinished = isFinished
    }

    public func status(for step: OnboardingStep) -> OnboardingStatus {
        statusByStep[step] ?? .pending
    }
}

public enum OnboardingFlow: Sendable {
    /// Steps that may be skipped (advance + mark `.skipped`).
    public static let optionalSteps: Set<OnboardingStep> = [.iptv, .twitch]

    public static func next(_ state: OnboardingState) -> OnboardingState {
        guard !state.isFinished else { return state }
        guard let index = OnboardingStep.allCases.firstIndex(of: state.step) else { return state }
        let nextIndex = OnboardingStep.allCases.index(after: index)
        guard nextIndex < OnboardingStep.allCases.endIndex else { return state }
        var copy = state
        copy.step = OnboardingStep.allCases[nextIndex]
        return copy
    }

    public static func previous(_ state: OnboardingState) -> OnboardingState {
        guard state.canGoBack else { return state }
        guard let index = OnboardingStep.allCases.firstIndex(of: state.step), index > 0 else {
            return state
        }
        var copy = state
        copy.step = OnboardingStep.allCases[OnboardingStep.allCases.index(before: index)]
        return copy
    }

    public static func markDone(_ state: OnboardingState, _ step: OnboardingStep) -> OnboardingState {
        var copy = state
        copy.statusByStep[step] = .done
        if step == .done {
            copy.isFinished = true
        } else if copy.step == step {
            copy = next(copy)
        }
        return copy
    }

    /// Skip an optional step: mark `.skipped` and advance. `done` is never skipped.
    /// Navigating back alone does not change statuses; an explicit skip does.
    public static func skip(_ state: OnboardingState, _ step: OnboardingStep) -> OnboardingState {
        guard optionalSteps.contains(step), step != .done else { return state }
        var copy = state
        copy.statusByStep[step] = .skipped
        if copy.step == step {
            copy = next(copy)
        }
        return copy
    }

    public static func jump(to step: OnboardingStep, in state: OnboardingState) -> OnboardingState {
        var copy = state
        copy.step = step
        copy.isFinished = false
        return copy
    }

    public static func reset() -> OnboardingState {
        OnboardingState()
    }
}

extension OnboardingState {
    public var canGoBack: Bool {
        guard !isFinished else { return false }
        guard let index = OnboardingStep.allCases.firstIndex(of: step) else { return false }
        return index > 0
    }

    /// Steps that appear on the final summary (everything before `.done`).
    public var summary: [(step: OnboardingStep, status: OnboardingStatus)] {
        OnboardingStep.allCases
            .filter { $0 != .done }
            .map { ($0, status(for: $0)) }
    }

    /// 1-based index among user-facing steps (welcome…twitch), excluding `.done`.
    public var progressIndex: Int {
        let visible = OnboardingStep.allCases.filter { $0 != .done }
        guard let index = visible.firstIndex(of: step) else {
            return visible.count
        }
        return visible.distance(from: visible.startIndex, to: index) + 1
    }

    public var progressCount: Int {
        OnboardingStep.allCases.filter { $0 != .done }.count
    }
}

/// Decides whether the Englobed source-setup wizard should appear.
///
/// Migration rule: a user already signed in when a build that does not yet know
/// the completion flag launches is **not** shown the wizard — the caller writes
/// the flag to completed. Only a user who just signed in from the sign-in screen
/// in this session is presented the flow.
public enum OnboardingGate: Sendable {
    public static func shouldPresent(
        isSignedIn: Bool,
        completedFlag: Bool,
        justSignedIn: Bool
    ) -> Bool {
        guard isSignedIn, !completedFlag else { return false }
        return justSignedIn
    }
}
