#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreUI

/// The compact Settings picker keeps the selection treatment of the onboarding cards.
///
/// The swatches are theme-independent graphics, so this needs no device colour
/// scheme — it simply binds the selection.
public struct CompactThemePicker: View {
    @Binding var selection: AppTheme
    @Environment(\.themePalette) private var palette

    public init(selection: Binding<AppTheme>) {
        self._selection = selection
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 16) {
            ForEach(AppTheme.pickerOrder) { theme in
                ThemeOptionCard(
                    theme: theme,
                    isSelected: selection == theme,
                    accent: palette.accent,
                    compact: true,
                    action: { selection = theme }
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

}

#endif
