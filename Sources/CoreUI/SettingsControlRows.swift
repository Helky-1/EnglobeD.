#if canImport(SwiftUI)
import SwiftUI

private extension EnvironmentValues {
    @Entry var settingsCardInset: CGFloat? = nil
}

/// The earliest y-coordinate for a divider after a description, even through nested row views.
private enum DescriptionBoundary: AlignmentID {
    static func defaultValue(in dimensions: ViewDimensions) -> CGFloat { dimensions[.bottom] }
    static let alignment = VerticalAlignment(Self.self)
}

private struct SettingsRowBoundaryLayout: Layout {
    let dividerInset: CGFloat?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let row = subviews[0].dimensions(in: proposal)
        var height = row.height
        if let dividerInset, let boundary = row[explicit: DescriptionBoundary.alignment] {
            // Both the row's existing padding and the divider's focus clearance count toward the gap.
            height = max(height, boundary - dividerInset)
        }
        return CGSize(width: row.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, anchor: .topLeading, proposal: proposal)
    }
}

public extension View {
    func settingsControlGroupPadding() -> some View {
        let inset = SettingsFormMetrics.groupInset
        return padding(inset).environment(\.settingsCardInset, inset)
    }
}

/// A control and its supporting copy form one row, including for group separators.
public struct SettingsDescribedControl<Control: View, Description: View>: View {
    private let control: Control
    private let description: Description
    @Environment(\.settingsCardInset) private var cardInset

    public init(@ViewBuilder control: () -> Control, @ViewBuilder description: () -> Description) {
        self.control = control()
        self.description = description()
    }

    public var body: some View {
        let descriptionSpacing = SettingsFormMetrics.relatedControlSpacing
        VStack(alignment: .leading, spacing: descriptionSpacing) {
            control
            Group { description }
                .settingsHelperText()
                .fixedSize(horizontal: false, vertical: true)
                .alignmentGuide(DescriptionBoundary.alignment) {
                    $0[.bottom] + (cardInset == nil ? 0 : SettingsFormMetrics.descriptionBoundarySpacing)
                }
                .padding(.bottom, cardInset.map { max(0, SettingsFormMetrics.descriptionBoundarySpacing - $0) }
                         ?? PlozzTheme.Spacing.medium)
        }
    }
}

/// Rows sharing a Settings container. Keep each control and its helper in one
/// child view so the separator follows both. Conditional rows retain their IDs.
public struct SettingsControlRows<Content: View>: View {
    private let nonTVSpacing: CGFloat
    private let dividerLeadingInset: CGFloat?
    private let content: Content
    @Environment(\.settingsFormTextInset) private var textInset

    public init(
        nonTVSpacing: CGFloat = SettingsFormMetrics.controlSpacing,
        dividerLeadingInset: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.nonTVSpacing = nonTVSpacing
        self.dividerLeadingInset = dividerLeadingInset
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    let hasDivider = row.id != rows.last?.id
                    let clearance = SettingsFormMetrics.dividerFocusClearance
                    SettingsRowBoundaryLayout(dividerInset: hasDivider ? clearance : nil) { row }
                    if hasDivider {
                        PlozzDivider()
                            .padding(.leading, dividerLeadingInset ?? textInset)
                            .padding(.trailing, textInset)
                            .padding(.vertical, clearance)
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                    }
                }
            }
        }
        .environment(\.settingsRowsHaveDividers, true)
    }
}
#endif
