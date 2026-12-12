#if canImport(SwiftUI)
import CoreUI
import EnglobeDCore
import FeatureTwitch
import FeatureTwitchCore
import SwiftUI
import TwitchKit

struct EnglobedOnboardingTwitchStep: View {
    let state: OnboardingState
    let onConfigured: () -> Void
    let onSkip: () -> Void

    @State private var linkModel = TwitchLinkSessionModel(client: LiveTwitchBrowsingClient())
    @State private var showsLink = false
    @FocusState private var focused: FocusTarget?
    @Namespace private var focusScope

    private enum FocusTarget: Hashable {
        case link, skip
    }

    private var isConfigured: Bool {
        TwitchConfig.default.isConfigured
    }

    var body: some View {
        EnglobedOnboardingLayout(
            state: state,
            title: Text("Link Twitch (optional)",
                         comment: "Title of the optional Twitch Englobed setup step."),
            message: message,
            visual: {
                Image(systemName: "play.tv.fill")
                    .font(.system(size: PlozzTheme.Spacing.xxxLarge * 2, weight: .light))
                    .foregroundStyle(.secondary)
            },
            actions: {
                VStack(alignment: .leading, spacing: PlozzTheme.Spacing.medium) {
                    if isConfigured {
                        Button {
                            showsLink = true
                            linkModel.start()
                        } label: {
                            Text("Link Twitch",
                                  comment: "Primary action on Englobed Twitch setup step.")
                                .frame(maxWidth: .infinity)
                                .plozzPageActionLabel()
                        }
                        .plozzPageActionButton(role: .primary)
                        .focused($focused, equals: .link)
                        .prefersDefaultFocus(true, in: focusScope)
                    }

                    Button(action: onSkip) {
                        Text(isConfigured ? "Skip" : "Continue",
                              comment: "Skip/continue on Englobed Twitch setup step.")
                            .frame(maxWidth: .infinity)
                            .plozzPageActionLabel()
                    }
                    .plozzPageActionButton(role: isConfigured ? .secondary : .primary)
                    .focused($focused, equals: .skip)
                    .prefersDefaultFocus(!isConfigured, in: focusScope)
                    .accessibilityHint(Text("Continue without linking Twitch",
                                            comment: "VoiceOver hint for Skip on Twitch setup."))
                }
            }
        )
        .focusScope(focusScope)
        .defaultFocus($focused, isConfigured ? .link : .skip)
        .fullScreenCover(isPresented: $showsLink) {
            TwitchLinkView(model: linkModel) {
                showsLink = false
            }
            .onChange(of: linkModel.phase) { _, phase in
                if case .connected = phase {
                    showsLink = false
                    onConfigured()
                }
            }
            .onExitCommand {
                showsLink = false
            }
        }
        .task {
            await linkModel.bootstrap()
        }
    }

    private var message: Text {
        if isConfigured {
            return Text(
                "Link your Twitch account for follows and recommendations. You can skip and do this later.",
                comment: "Blurb when Twitch Client ID is configured."
            )
        }
        return Text(
            "Twitch isn’t configured in this build. You can continue — linking will be available when a Client ID is set.",
            comment: "Neutral message when TWITCH_CLIENT_ID is missing."
        )
    }
}
#endif
