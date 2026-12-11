#if canImport(SwiftUI)
import SwiftUI

public enum ActionButtonProminence {
    case primary
    case secondary
}

public extension View {
    /// Regular secondary actions, independent of the surrounding row or header typography.
    func plozzInlineActionButton(iconOnly: Bool = false) -> some View {
        labelStyle(InlineActionLabelStyle(iconOnly: iconOnly))
            .plozzActionButton(role: .secondary)
            .buttonBorderShape(iconOnly ? .circle : .capsule)
            .controlSize(.regular)
            .font(.body)
            .settingsControlTarget()
    }

    func plozzActionButton(role: ActionButtonProminence = .primary) -> some View {
        modifier(NativeActionButtonModifier(prominence: role))
    }

    @ViewBuilder
    func plozzPageActionButton(role: ActionButtonProminence = .primary, size: ControlSize = .large) -> some View {
        plozzActionButton(role: role)
    }

    /// Full-width mobile page actions share label metrics; toolbars keep native sizing.
    @ViewBuilder
    func plozzPageActionLabel() -> some View {
        self
    }
}


private struct InlineActionLabelStyle: LabelStyle {
    let iconOnly: Bool
    @ScaledMetric(relativeTo: .body) private var spacing = PlozzTheme.Spacing.xxSmall

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        label(configuration)
    }

    @ViewBuilder
    private func label(_ configuration: Configuration) -> some View {
        if iconOnly {
            Label(configuration)
                .labelStyle(.iconOnly)
        } else {
            HStack(spacing: spacing) {
                configuration.icon.accessibilityHidden(true)
                configuration.title
            }
        }
    }
}

private struct NativeActionButtonModifier: ViewModifier {
    let prominence: ActionButtonProminence
    var usesPageActionAppearance = false
    @Environment(\.themePalette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    @ViewBuilder
    func body(content: Content) -> some View {
        switch prominence {
        case .primary:
            primary(content)
        case .secondary:
            if #available(iOS 26.0, tvOS 26.0, *) {
                content.buttonStyle(.glass)
            } else {
                content.buttonStyle(.bordered)
            }
        }
    }

    @ViewBuilder
    private func primary(_ content: Content) -> some View {
        let button = content
        if #available(iOS 26.0, tvOS 26.0, *) {
            if usesPageActionAppearance && !isEnabled {
                button.buttonStyle(.glass)
            } else {
                button.buttonStyle(.glassProminent)
            }
        } else {
            button.buttonStyle(.borderedProminent)
        }
    }
}
#endif
