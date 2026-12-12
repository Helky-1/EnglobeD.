import CoreUI
import SwiftUI

/// Local Settings-style panel so FeatureStremio can render titled surfaces without
/// importing FeatureSettings (which depends on FeatureStremio).
struct SettingsPanel<Content: View>: View {
    let title: LocalizedStringResource?
    var footer: LocalizedStringResource?
    var contentPadding: EdgeInsets
    @ViewBuilder let content: Content

    init(
        title: LocalizedStringResource? = nil,
        footer: LocalizedStringResource? = nil,
        contentPadding: EdgeInsets = EdgeInsets(
            top: SettingsFormMetrics.pageInset,
            leading: SettingsFormMetrics.pageInset,
            bottom: SettingsFormMetrics.pageInset,
            trailing: SettingsFormMetrics.pageInset
        ),
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.footer = footer
        self.contentPadding = contentPadding
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let title {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(1.0)
                    .plozzForeground(.secondary)
            }
            content
            if let footer {
                Text(footer)
                    .font(SettingsRowMetrics.helperFont)
                    .plozzForeground(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(contentPadding)
        .settingsGroupSurface(cornerRadius: PlozzTheme.Metrics.mediumCardCornerRadius)
    }
}
