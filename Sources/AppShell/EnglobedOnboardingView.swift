#if canImport(SwiftUI)
import CoreModels
import CoreUI
import EnglobeDCore
import SwiftUI

/// Post–Stremio Englobed source setup: welcome/language → addons → IPTV → Twitch → done.
struct EnglobedOnboardingView: View {
    @Binding var state: OnboardingState
    let deviceID: String
    let stremioAuthKey: String?
    let onFinished: () -> Void
    let onIPTVAuthenticated: (UserSession) throws -> Void

    @Environment(\.themePalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var direction: OnboardingNavigationDirection = .forward

    var body: some View {
        ZStack {
            SettingsPageBackground()
            VStack(spacing: 0) {
                HStack {
                    PlozzBrandArtwork(.wordmark)
                        .frame(width: 140, height: 56)
                        .accessibilityHidden(true)
                    Spacer()
                }
                .padding(.horizontal, PlozzTheme.Spacing.xxxLarge)
                .padding(.top, PlozzTheme.Spacing.xLarge)

                ZStack {
                    stepContent
                        .id(state.step)
                        .transition(
                            OnboardingPageMotion.transition(
                                direction: direction,
                                reduceMotion: reduceMotion
                            )
                        )
                }
                .animation(OnboardingPageMotion.animation(reduceMotion: reduceMotion), value: state.step)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .environment(\.colorScheme, palette.isLight ? .light : .dark)
        .onExitCommand(perform: handleBack)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch state.step {
        case .welcome:
            EnglobedOnboardingWelcomeStep(state: state) {
                advance { OnboardingFlow.markDone($0, .welcome) }
            }
        case .addons:
            EnglobedOnboardingAddonsStep(state: state, authKey: stremioAuthKey) {
                advance { OnboardingFlow.markDone($0, .addons) }
            }
        case .iptv:
            EnglobedOnboardingIPTVStep(
                state: state,
                deviceID: deviceID,
                onConfigured: { advance { OnboardingFlow.markDone($0, .iptv) } },
                onSkip: { advance { OnboardingFlow.skip($0, .iptv) } },
                onAuthenticated: onIPTVAuthenticated
            )
        case .twitch:
            EnglobedOnboardingTwitchStep(
                state: state,
                onConfigured: { advance { OnboardingFlow.markDone($0, .twitch) } },
                onSkip: { advance { OnboardingFlow.skip($0, .twitch) } }
            )
        case .done:
            EnglobedOnboardingDoneStep(
                state: state,
                onOpen: {
                    state = OnboardingFlow.markDone(state, .done)
                    onFinished()
                },
                onConfigure: { step in
                    direction = .backward
                    withAnimation(OnboardingPageMotion.animation(reduceMotion: reduceMotion)) {
                        state = OnboardingFlow.jump(to: step, in: state)
                    }
                }
            )
        }
    }

    private func advance(_ transform: (OnboardingState) -> OnboardingState) {
        direction = .forward
        withAnimation(OnboardingPageMotion.animation(reduceMotion: reduceMotion)) {
            state = transform(state)
        }
    }

    private func handleBack() {
        guard state.canGoBack else { return }
        direction = .backward
        withAnimation(OnboardingPageMotion.animation(reduceMotion: reduceMotion)) {
            state = OnboardingFlow.previous(state)
        }
    }
}
#endif
