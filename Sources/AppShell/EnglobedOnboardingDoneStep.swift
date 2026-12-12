#if canImport(SwiftUI)
import CoreUI
import EnglobeDCore
import SwiftUI

struct EnglobedOnboardingDoneStep: View {
    let state: OnboardingState
    let onOpen: () -> Void
    let onConfigure: (OnboardingStep) -> Void

    @Environment(\.themePalette) private var palette
    @FocusState private var focusedOpen: Bool
    @Namespace private var focusScope

    private var rows: [SummaryRow] {
        state.summary.map { SummaryRow(step: $0.step, status: $0.status) }
    }

    var body: some View {
        EnglobedOnboardingLayout(
            state: state,
            title: Text("You're set", comment: "Title of the Englobed setup completion step."),
            message: Text(
                "Here's what you configured. Open Englobed whenever you're ready.",
                comment: "Blurb on the Englobed setup completion step."
            ),
            visual: {
                Image(systemName: "checkmark.circle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(palette.secondaryText)
            },
            actions: {
                VStack(alignment: .leading, spacing: PlozzTheme.Spacing.medium) {
                    ForEach(rows) { entry in
                        summaryRow(step: entry.step, status: entry.status)
                    }

                    Button(action: onOpen) {
                        Text("Open Englobed",
                              comment: "Primary button finishing Englobed source setup.")
                            .frame(maxWidth: .infinity)
                            .plozzPageActionLabel()
                    }
                    .plozzPageActionButton(role: .primary)
                    .focused($focusedOpen)
                    .prefersDefaultFocus(true, in: focusScope)
                }
            }
        )
        .focusScope(focusScope)
        .defaultFocus($focusedOpen, true)
    }

    @ViewBuilder
    private func summaryRow(step: OnboardingStep, status: OnboardingStatus) -> some View {
        HStack(spacing: PlozzTheme.Spacing.medium) {
            Image(systemName: status == .done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(status == .done ? palette.primaryText : palette.secondaryText)
            Text(title(for: step))
                .font(.title3.weight(.medium))
                .foregroundStyle(status == .done ? palette.primaryText : palette.secondaryText)
            Spacer(minLength: PlozzTheme.Spacing.medium)
            if status == .skipped {
                Button {
                    onConfigure(step)
                } label: {
                    Text("Configure", comment: "Return to a skipped Englobed setup step.")
                }
                .plozzPageActionButton(role: .secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            Text(
                "\(title(for: step)), \(statusLabel(status))",
                comment: "VoiceOver summary row. arg1=step title, arg2=done or skipped."
            )
        )
    }

    private func title(for step: OnboardingStep) -> String {
        switch step {
        case .welcome:
            String(localized: "Welcome & language", comment: "Summary label for welcome step.")
        case .addons:
            String(localized: "Addons", comment: "Summary label for addons step.")
        case .iptv:
            String(localized: "IPTV", comment: "Summary label for IPTV step.")
        case .twitch:
            String(localized: "Twitch", comment: "Summary label for Twitch step.")
        case .done:
            String(localized: "Done", comment: "Summary label for done step.")
        }
    }

    private func statusLabel(_ status: OnboardingStatus) -> String {
        switch status {
        case .done:
            String(localized: "done", comment: "VoiceOver status when a setup step was completed.")
        case .skipped, .pending:
            String(localized: "skipped", comment: "VoiceOver status when a setup step was skipped.")
        }
    }

    private struct SummaryRow: Identifiable {
        var id: OnboardingStep { step }
        let step: OnboardingStep
        let status: OnboardingStatus
    }
}
#endif
