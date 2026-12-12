#if canImport(SwiftUI)
import CoreModels
import CoreUI
import EnglobeDCore
import FeatureAuth
import SwiftUI

struct EnglobedOnboardingIPTVStep: View {
    let state: OnboardingState
    let deviceID: String
    let onConfigured: () -> Void
    let onSkip: () -> Void
    let onAuthenticated: (UserSession) throws -> Void

    @State private var showsPairing = false
    @FocusState private var focused: FocusTarget?
    @Namespace private var focusScope

    private enum FocusTarget: Hashable {
        case add, skip
    }

    var body: some View {
        EnglobedOnboardingLayout(
            state: state,
            title: Text("Add IPTV (optional)",
                         comment: "Title of the optional IPTV Englobed setup step."),
            message: Text(
                "Bring a playlist (M3U) and optional TV guide. You can skip and add one later in Settings.",
                comment: "Blurb for optional IPTV setup."
            ),
            visual: {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: PlozzTheme.Spacing.xxxLarge * 2, weight: .light))
                    .foregroundStyle(.secondary)
            },
            actions: {
                VStack(alignment: .leading, spacing: PlozzTheme.Spacing.medium) {
                    Button {
                        showsPairing = true
                    } label: {
                        Text("Add an IPTV playlist",
                              comment: "Primary action on Englobed IPTV setup step.")
                            .frame(maxWidth: .infinity)
                            .plozzPageActionLabel()
                    }
                    .plozzPageActionButton(role: .primary)
                    .focused($focused, equals: .add)
                    .prefersDefaultFocus(true, in: focusScope)

                    Button(action: onSkip) {
                        Text("Skip", comment: "Skip optional Englobed IPTV setup.")
                            .frame(maxWidth: .infinity)
                            .plozzPageActionLabel()
                    }
                    .plozzPageActionButton(role: .secondary)
                    .focused($focused, equals: .skip)
                    .accessibilityHint(Text("Continue without adding IPTV",
                                            comment: "VoiceOver hint for Skip on IPTV setup."))
                }
            }
        )
        .focusScope(focusScope)
        .defaultFocus($focused, .add)
        .fullScreenCover(isPresented: $showsPairing) {
            IPTVSignInView(
                deviceID: deviceID,
                showsCancelButton: true,
                onAuthenticated: { session in
                    try onAuthenticated(session)
                    showsPairing = false
                    onConfigured()
                },
                onCancel: {
                    showsPairing = false
                }
            )
            .onExitCommand {
                showsPairing = false
            }
        }
    }
}
#endif
