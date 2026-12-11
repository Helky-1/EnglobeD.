import CoreModels
import CoreUI
import FeatureLiveTVCore
import SwiftUI

/// Empty Live TV state: one primary action — add an M3U / Xtream playlist.
struct LiveTVSetupWelcome: View {
    let addPlaylist: () -> Void
    /// Retained for call-site compatibility; Englobed does not offer media servers.
    let useServer: () -> Void
    var issue: LocalizedStringResource? = nil
    var serverStatuses: [LiveTVServerEnrollmentStatus] = []
    var retryServers: (() -> Void)?
    var createChannel: (() -> Void)?
    var retryLibrary: (() -> Void)?
    var automaticChannels: LiveTVAutomaticChannelsState? = nil
    @Environment(\.themePalette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.plozzReduceTransparency) private var reduceTransparency
    @Environment(\.plozzReducePanelGlass) private var reducePanelGlass
    @FocusState private var playlistFocused: Bool

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(alignment: .leading, spacing: PlozzTheme.Spacing.large) {
                    let width = min(geometry.size.width - 2 * PlozzTheme.Spacing.xLarge, 1560)
                    let wide = width >= 980 && !typeSize.isAccessibilitySize
                    let layout = wide ? AnyLayout(HStackLayout(spacing: PlozzTheme.Spacing.xxxLarge))
                        : AnyLayout(VStackLayout(alignment: .leading, spacing: PlozzTheme.Spacing.large))
                    layout {
                        heading(stacked: wide)
                            .frame(width: wide ? width * 0.28 : nil)
                        choices
                    }
                    .padding(wide ? PlozzTheme.Spacing.xxxLarge : PlozzTheme.Spacing.large)
                    .background { panel }
                    Text(
                        "Connect playlists you are authorized to access. Englobed does not provide TV content or channel subscriptions.",
                        comment: "Legal/help footer on the Live TV empty setup screen."
                    )
                        .font(.footnote)
                        .foregroundStyle(palette.secondaryText)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    feedback
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 1560)
                .padding(PlozzTheme.Spacing.xLarge)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollIndicators(.hidden)
        }
        .tint(palette.accent)
        .defaultFocus($playlistFocused, true)
        .onAppear { playlistFocused = true }
        .accessibilityIdentifier("live-tv-source-welcome")
    }

    private func heading(stacked: Bool = false) -> some View {
        let title = stacked
            ? Text("Set up\nLive TV", comment: "Wide TV setup heading. Break the phrase across two balanced lines.")
            : Text("Set up Live TV")
        return title
            .font(.largeTitle.weight(.semibold))
            .foregroundStyle(palette.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text("Set up Live TV"))
            .accessibilityAddTraits(.isHeader)
    }

    private var panel: some View {
        Color.clear
            .plozzGlassPanel(cornerRadius: PlozzTheme.Metrics.Radius.panel + PlozzTheme.Spacing.medium, scrimOpacity: 0)
            .environment(\.plozzReduceTransparency, reduceTransparency || reducePanelGlass)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var choices: some View {
        VStack(spacing: PlozzTheme.Spacing.large / 2) {
            LiveTVSetupRow(action: addPlaylist) {
                Text("Add a playlist", comment: "Primary Live TV empty-state action for M3U/Xtream.")
            }
            .focused($playlistFocused)
            .accessibilityIdentifier("live-tv-setup-playlist")
            Text(
                "Paste an M3U URL or Xtream Codes credentials. Channels appear in the guide after the playlist loads.",
                comment: "Helper under the Add a playlist button on Live TV empty state."
            )
            .font(.callout)
            .foregroundStyle(palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(SettingsFocusButtonStyle(size: .contained))
    }

    @ViewBuilder private var feedback: some View {
        if let automaticChannels, automaticChannels.needsEmptyState {
            LiveTVAutomaticChannelsStatusView(state: automaticChannels)
        }
        if let issue {
            Label { Text(issue) } icon: { Image(systemName: "exclamationmark.triangle") }
            if let retryLibrary {
                Button("Retry library channels", action: retryLibrary)
                    .plozzActionButton(role: .secondary)
            }
        }
        ForEach(serverStatuses) { status in
            LiveTVEnrollmentStatusRow(status: status)
        }
        if serverStatuses.contains(where: { $0.failure != nil }), let retryServers {
            Button("Retry", action: retryServers)
                .plozzActionButton(role: .secondary)
        }
    }
}

private struct LiveTVSetupRow<Title: View>: View {
    let action: () -> Void
    @ViewBuilder let title: () -> Title

    var body: some View {
        Button(action: action) {
            HStack(spacing: PlozzTheme.Spacing.small) {
                title()
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.forward").font(.subheadline.weight(.semibold))
                    .settingsRowSecondary().accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, PlozzTheme.Spacing.medium)
            .padding(.vertical, PlozzTheme.Spacing.medium)
            .frame(minHeight: 112)
            .contentShape(.rect(cornerRadius: PlozzTheme.Metrics.Radius.panel))
        }
        .clipShape(.rect(cornerRadius: PlozzTheme.Metrics.Radius.panel))
    }
}

private struct LiveTVEnrollmentStatusRow: View {
    let status: LiveTVServerEnrollmentStatus
    @Environment(\.themePalette) private var palette
    @Environment(ProfilesModel.self) private var profiles: ProfilesModel?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: profiles?.activeProfile.sourceNames?[status.choice.id] ?? status.choice.name).font(.headline)
            if status.phase == .loading {
                ProgressView("Checking Live TV access...")
            } else if let failure = status.failure {
                Text(failure.userDescription).settingsRowSecondary()
            } else if let availability = status.availability {
                LiveTVServerAvailabilitySummary(availability: availability)
            }
        }
    }
}
