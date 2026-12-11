#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreUI
import PublicMetaDBService

struct IntegrationsDetailView: View {
    var publicMetaDB: PublicMetaDBService? = nil
    var makePublicMetaDBHistoryImport: (@MainActor () -> TrackerHistoryImportSession)? = nil
    @Bindable var playback: PlaybackSettingsModel
    let serverCount: Int
    @Environment(\.settingsInWorkspace) private var inWorkspace
    @Environment(SettingsSearchRequest.self) private var searchRequest: SettingsSearchRequest?

    @ViewBuilder private var trackerPage: some View {
        if let searchRequest, let account = SettingsSearchCatalog.entry(id: searchRequest.targetID)?.page.trackerAccount {
            if account.rowID == "publicmetadb", let publicMetaDB {
                SettingsFormRowPage(row: publicMetaDBRow, showsBack: false)
            } else {
                ContentUnavailableView("Setting unavailable", systemImage: "magnifyingglass")
            }
        } else {
            SettingsSplitLayout(title: "Trackers", rows: rows)
        }
    }

    var body: some View {
        trackerPage
    }

    private var canSyncAcrossServers: Bool { serverCount >= 2 }

    private var rows: [SettingsSplitRow] {
        @Bindable var playback = playback
        var trackers: [SettingsSplitRow] = [
            SettingsSplitRow(
                id: "watch-sync",
                verbatimTitle: "Watch status",
                description: "Keep watched and in-progress state aligned across connected servers.",
            ) {
                Toggle("Sync across servers", isOn: $playback.settings.syncWatchAcrossServers)
                    .disabled(!canSyncAcrossServers)
                    .settingsSearchAnchor("cross-server-watch-sync")
            },
        ]
        if let publicMetaDB {
            var row = publicMetaDBRow
            if inWorkspace {
                row = row.page(summary: PublicMetaDBConnectionStatus(phase: publicMetaDB.phase).text).groupedContent()
            }
            trackers.append(row)
        }
        return trackers
    }

    private var publicMetaDBRow: SettingsSplitRow {
        SettingsSplitRow(
            id: "publicmetadb",
            verbatimTitle: "PublicMetaDB"
        ) {
            if let publicMetaDB {
                PublicMetaDBSettingsContent(
                    service: publicMetaDB,
                    makeHistoryImport: makePublicMetaDBHistoryImport
                )
            }
        }
    }
}

/// Keep the credential-bearing QR payload separate from its human-readable website.
struct TrackerPhoneEntryPanel<Controls: View>: View {
    let instruction: LocalizedStringKey?
    let qrPayload: String?
    let website: String
    @ViewBuilder let controls: Controls

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let instruction {
                Text(instruction)
                    .font(.callout)
                    .plozzForeground(.secondary)
            }
            HStack(alignment: .center, spacing: 32) {
                if let qrPayload {
                    QRCodeView(qrPayload)
                        .frame(width: 160, height: 160)
                        .padding(10)
                        .background(.white, in: RoundedRectangle(cornerRadius: PlozzTheme.Metrics.Radius.control))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("QR code")
                        .accessibilityAddTraits(.isImage)
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: website)
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    controls
                }
            }
        }
    }
}

/// Open-source credits & licensing.
struct AttributionsDetailView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SettingsPageHeader(SettingsCopy.attributions)
                Text(PlozzAttributions.introduction)
                    .font(.callout)
                    .plozzForeground(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(PlozzAttributions.entries) { entry in
                    AttributionCard(
                        title: entry.title,
                        text: entry.detail,
                        licenses: entry.licenses
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PlozzTheme.Metrics.screenPadding)
            .padding(.vertical, 24)
        }
        .scrollClipDisabled()
    }
}

private struct AttributionCard: View {
    let title: String
    let text: String
    var licenses: [PlozzAttributionLicense] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(title).font(.headline.weight(.semibold))
                Spacer()
                ForEach(licenses) { badge in
                    licenseBadge(badge)
                }
            }
            Text(text)
                .font(.callout)
                .plozzForeground(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .plozzFocusableCard(cornerRadius: PlozzTheme.Metrics.mediumCardCornerRadius)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(title). " + licenses.map(\.label).joined(separator: ", ") + ". \(text)"))
    }

    private func licenseBadge(_ license: PlozzAttributionLicense) -> some View {
        Text(license.label)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule().fill(licenseTint(license.family).opacity(0.7))
            )
    }

    private func licenseTint(_ family: PlozzAttributionLicense.Family) -> Color {
        switch family {
        case .gpl: Color(red: 0.85, green: 0.25, blue: 0.25)
        case .lgpl: Color(red: 0.9, green: 0.45, blue: 0.2)
        case .mit: Color(red: 0.2, green: 0.65, blue: 0.35)
        case .apache: Color(red: 0.2, green: 0.5, blue: 0.8)
        case .bsd: Color(red: 0.4, green: 0.55, blue: 0.7)
        case .cc0: Color(red: 0.5, green: 0.5, blue: 0.5)
        case .isc: Color(red: 0.3, green: 0.6, blue: 0.5)
        case .ofl: Color(red: 0.45, green: 0.45, blue: 0.8)
        case .api: Color(red: 0.55, green: 0.4, blue: 0.7)
        }
    }
}

#endif