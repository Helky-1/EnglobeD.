import CoreUI
import FeatureStremioCore
import SwiftUI

public struct StremioAddonsSettingsView: View {
    @State private var model: StremioAddonsSettingsViewModel
    @State private var isReordering = false
    @FocusState private var focusedRefresh: Bool
    @Namespace private var focusScope

    public init(model: StremioAddonsSettingsViewModel) {
        _model = State(initialValue: model)
    }

    public init(accountID: String, authKey: String) {
        self.init(model: StremioAddonsSettingsViewModel(accountID: accountID, authKey: authKey))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SettingsPageHeader(Text("Addons"))
                Text("Manage your addons in the Stremio app or website.")
                    .font(.callout)
                    .plozzForeground(.secondary)
                if let issue = model.issue {
                    Label(issue, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
                if model.isLoading {
                    ProgressView("Loading addons…")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("stremio-addons-loading")
                } else if model.descriptors.isEmpty {
                    emptyState
                } else {
                    addonList
                }
                Button(action: model.refresh) {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(SettingsFormButtonStyle())
                .disabled(model.isRefreshing || model.isLoading)
                .focused($focusedRefresh)
                .accessibilityIdentifier("stremio-addons-refresh")
            }
            .padding(.vertical, 8)
        }
        .focusScope(focusScope)
        .tvOSPrefersDefaultFocus(!model.descriptors.isEmpty, in: focusScope)
        .defaultFocus($focusedRefresh, model.descriptors.isEmpty)
        .task(id: model.accountID) { model.startLoading() }
        .onDisappear { model.cancel() }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No addons yet",
            systemImage: "puzzlepiece.extension",
            description: Text("Install addons in Stremio, then refresh here.")
        )
        .focusSection()
    }

    private var addonList: some View {
        LiftableReorderList(
            sections: model.sections,
            disabledSectionTitle: Self.disabledSectionTitle,
            disabledPlaceholder: Self.disabledPlaceholder,
            requiredEnabled: model.requiredDisabled,
            isLifting: $isReordering,
            visibilityActions: .enableDisable,
            row: { transportURL in
                let descriptor = model.descriptor(for: transportURL)
                let title = descriptor?.manifest.name ?? transportURL
                let subtitle: Text? = descriptor?.manifest.behaviorHints.configurationRequired == true
                    ? Text("Configuration required")
                    : nil
                return LiftableReorderList.Row(
                    title: Text(title),
                    providerKind: .stremio,
                    subtitle: subtitle
                )
            },
            onChange: { model.persist($0) }
        )
        .disabled(model.isRefreshing)
        .tvOSFocusSection()
    }

    private static let disabledSectionTitle = LocalizedStringResource(
        "stremioAddons.disabledDivider",
        defaultValue: "Disabled",
        comment: "Divider in the Stremio addons list; addons below it are turned off."
    )

    private static let disabledPlaceholder = LocalizedStringResource(
        "stremioAddons.disabledPlaceholder.tv",
        defaultValue: "Move an addon here to stop using it.",
        comment: "Empty-state drop target under the Disabled divider on Apple TV."
    )
}