#if canImport(SwiftUI)
import CoreUI
import EnglobeDCore
import ProviderStremio
import SwiftUI

struct EnglobedOnboardingAddonsStep: View {
    let state: OnboardingState
    let authKey: String?
    let onContinue: () -> Void

    @State private var addonCount: Int?
    @State private var isLoading = false
    @State private var loadFailed = false
    @FocusState private var focusedContinue: Bool
    @Namespace private var focusScope

    var body: some View {
        EnglobedOnboardingLayout(
            state: state,
            title: Text("Your Stremio addons",
                         comment: "Title of the Englobed addons setup step."),
            message: message,
            visual: {
                Image(systemName: "puzzlepiece.extension.fill")
                    .font(.system(size: PlozzTheme.Spacing.xxxLarge * 2, weight: .light))
                    .foregroundStyle(.secondary)
            },
            actions: {
                VStack(alignment: .leading, spacing: PlozzTheme.Spacing.medium) {
                    if isLoading {
                        ProgressView()
                            .accessibilityLabel(Text("Loading addons",
                                                     comment: "VoiceOver while addon count loads."))
                    } else if loadFailed {
                        InlineErrorMessage(
                            Text("Couldn't load your addons right now. You can continue and manage them later.",
                                  comment: "Error on Englobed addons setup step.")
                        )
                    }

                    Button(action: onContinue) {
                        Text("Continue", comment: "Primary continue on Englobed addons step.")
                            .frame(maxWidth: .infinity)
                            .plozzPageActionLabel()
                    }
                    .plozzPageActionButton(role: .primary)
                    .focused($focusedContinue)
                    .prefersDefaultFocus(true, in: focusScope)
                    .disabled(isLoading)
                }
            }
        )
        .focusScope(focusScope)
        .defaultFocus($focusedContinue, true)
        .task(id: authKey ?? "") {
            await loadAddonCount()
        }
    }

    private var message: Text {
        if isLoading {
            return Text("Checking the addons on your Stremio account…",
                         comment: "Loading copy on Englobed addons step.")
        }
        if let addonCount {
            if addonCount == 0 {
                return Text(
                    "No addons yet. Add them on a phone or computer at stremio.com — nothing to do here.",
                    comment: "Zero-addon guidance on Englobed setup."
                )
            }
            return Text(
                "\(addonCount) addons are ready with your account.",
                comment: "Addon count summary on Englobed setup. The number is interpolated."
            )
        }
        return Text(
            "Addons come with your Stremio account. You can manage them later in Settings.",
            comment: "Fallback addons blurb when count is unavailable."
        )
    }

    private func loadAddonCount() async {
        guard let authKey, !authKey.isEmpty else {
            addonCount = nil
            loadFailed = false
            isLoading = false
            return
        }
        isLoading = true
        loadFailed = false
        defer { isLoading = false }
        do {
            // Prefer cache when present (refresh: false still hits network if empty).
            let addons = try await StremioProvider.fetchAddons(authKey: authKey, refresh: false)
            addonCount = addons.count
        } catch {
            loadFailed = true
            addonCount = nil
        }
    }
}
#endif
