#if canImport(SwiftUI)
import EnglobeDCore
import SwiftUI
import CoreUI

/// Shared two-column shell for Englobed source-setup steps.
struct EnglobedOnboardingLayout<Visual: View, Actions: View>: View {
    let state: OnboardingState
    let title: Text
    let message: Text
    @ViewBuilder var visual: () -> Visual
    @ViewBuilder var actions: () -> Actions

    @Environment(\.themePalette) private var palette

    var body: some View {
        HStack(alignment: .center, spacing: PlozzTheme.Spacing.xxLarge) {
            visual()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: PlozzTheme.Spacing.large) {
                EnglobedOnboardingProgressDots(state: state)
                title
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(palette.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                message
                    .font(.title3)
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineLimit(2)
                actions()
                    .focusSection()
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding(.trailing, PlozzTheme.Spacing.xxxLarge)
        }
        // tvOS overscan-safe inset (~80 pt) built from design tokens.
        .padding(.horizontal, PlozzTheme.Spacing.xxxLarge + PlozzTheme.Spacing.xLarge)
        .padding(.vertical, PlozzTheme.Spacing.xxLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
#endif
