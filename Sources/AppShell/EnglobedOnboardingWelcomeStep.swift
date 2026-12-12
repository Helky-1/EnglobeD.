#if canImport(SwiftUI)
import CoreModels
import CoreUI
import EnglobeDCore
import SwiftUI

struct EnglobedOnboardingWelcomeStep: View {
    let state: OnboardingState
    let onContinue: () -> Void

    @Environment(AppLanguageSettingsModel.self) private var languageModel
    @FocusState private var focused: FocusTarget?
    @Namespace private var focusScope

    private enum FocusTarget: Hashable {
        case language(String)
        case start
    }

    private var languages: [AppLanguage] {
        AppLanguage.available().filter { language in
            switch language {
            case .system: return true
            case let .explicit(code):
                return code == "en" || code == "fr" || code.hasPrefix("en-") || code.hasPrefix("fr-")
            }
        }
    }

    var body: some View {
        EnglobedOnboardingLayout(
            state: state,
            title: Text("Welcome to Englobed",
                         comment: "Title of the first Englobed source-setup screen."),
            message: Text(
                "Stremio, IPTV, and Twitch on your Apple TV. Pick a language to get started.",
                comment: "Two-line welcome blurb under the Englobed setup title."
            ),
            visual: {
                VStack(spacing: PlozzTheme.Spacing.medium) {
                    PlozzBrandArtwork(.neutral)
                        .frame(width: 160, height: 160)
                    PlozzBrandArtwork(.wordmark)
                        .frame(width: 260, height: 120)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "Englobed"))
            },
            actions: {
                VStack(alignment: .leading, spacing: PlozzTheme.Spacing.medium) {
                    Text("Language", comment: "Label above the language list on Englobed welcome.")
                        .font(.headline)
                    ForEach(languages) { language in
                        Button {
                            languageModel.language = language
                        } label: {
                            HStack {
                                Text(label(for: language))
                                    .font(.title3.weight(.medium))
                                Spacer(minLength: PlozzTheme.Spacing.medium)
                                if languageModel.language == language {
                                    Image(systemName: "checkmark")
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .plozzPageActionLabel()
                        }
                        .plozzPageActionButton(
                            role: languageModel.language == language ? .primary : .secondary
                        )
                        .focused($focused, equals: .language(language.id))
                        .accessibilityLabel(Text(label(for: language)))
                    }

                    Button(action: onContinue) {
                        Text("Get started", comment: "Primary button on Englobed welcome step.")
                            .frame(maxWidth: .infinity)
                            .plozzPageActionLabel()
                    }
                    .plozzPageActionButton(role: .primary)
                    .focused($focused, equals: .start)
                    .prefersDefaultFocus(true, in: focusScope)
                }
            }
        )
        .focusScope(focusScope)
        .defaultFocus($focused, .start)
        .onAppear { focused = .start }
    }

    private func label(for language: AppLanguage) -> String {
        switch language {
        case .system:
            return String(localized: AppLanguage.systemOptionTitle)
        case .explicit:
            return language.endonym ?? language.id
        }
    }
}
#endif
