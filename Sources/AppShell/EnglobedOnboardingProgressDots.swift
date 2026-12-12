#if canImport(SwiftUI)
import EnglobeDCore
import SwiftUI
import CoreUI

struct EnglobedOnboardingProgressDots: View {
    let state: OnboardingState
    @Environment(\.themePalette) private var palette

    var body: some View {
        HStack(spacing: PlozzTheme.Spacing.xSmall) {
            ForEach(0..<state.progressCount, id: \.self) { index in
                Circle()
                    .fill(index < state.progressIndex
                          ? palette.primaryText.opacity(0.9)
                          : palette.primaryText.opacity(0.25))
                    .frame(
                        width: PlozzTheme.Spacing.small - PlozzTheme.Spacing.xxSmall,
                        height: PlozzTheme.Spacing.small - PlozzTheme.Spacing.xxSmall
                    )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(
                "Step \(state.progressIndex) of \(state.progressCount)",
                comment: "VoiceOver progress for Englobed source setup. arg1=current, arg2=total."
            )
        )
    }
}
#endif
