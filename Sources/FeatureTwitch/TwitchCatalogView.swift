import CoreUI
import FeatureTwitchCore
import SwiftUI

public struct TwitchCatalogView: View {
    @Bindable var model: TwitchCatalogModel
    var needsReauthentication: Bool
    var onRefresh: () async -> Void
    var onSelectStream: (TwitchStreamCardModel) -> Void
    var onSelectCategory: (TwitchCategoryCardModel) -> Void
    var onOpenSearch: () -> Void
    var onRelink: () -> Void

    @FocusState private var focused: FocusID?
    @State private var refreshToken = UUID()
    private enum FocusID: Hashable {
        case refresh, search, stream(String), category(String), relink
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                if needsReauthentication {
                    reauthBanner
                }

                toolbar

                section(
                    title: "Following (Live)",
                    empty: "Nobody you follow is live",
                    state: model.following
                ) { card in
                    streamButton(card)
                }

                section(
                    title: "Recommended",
                    empty: "No recommendations yet",
                    state: model.recommended
                ) { card in
                    streamButton(card)
                }

                section(
                    title: "Trending",
                    empty: "No trending streams",
                    state: model.trending
                ) { card in
                    streamButton(card)
                }

                categorySection
            }
            .padding(.horizontal, PlozzTheme.Metrics.screenPadding)
            .padding(.vertical, 24)
        }
        .navigationTitle("Twitch")
        .background { SettingsPageBackground() }
        .defaultFocus($focused, initialFocus)
        .onAppear { focused = initialFocus }
        .onChange(of: model.focusedStreamID) { _, id in
            if let id { focused = .stream(id) }
        }
        .task(id: refreshToken) {
            await onRefresh()
        }
    }

    private var initialFocus: FocusID {
        if let id = model.focusedStreamID { return .stream(id) }
        if model.hasAnyContent {
            if let first = model.following.items.first ?? model.recommended.items.first ?? model.trending.items.first {
                return .stream(first.id)
            }
            if let first = model.categories.items.first {
                return .category(first.id)
            }
        }
        return .refresh
    }

    private var toolbar: some View {
        HStack(spacing: 16) {
            Button {
                refreshToken = UUID()
            } label: {
                Label(model.isRefreshing ? "Refreshing…" : "Refresh", systemImage: "arrow.clockwise")
            }
            .disabled(model.isRefreshing)
            .focused($focused, equals: .refresh)

            Button(action: onOpenSearch) {
                Label("Search", systemImage: "magnifyingglass")
            }
            .focused($focused, equals: .search)
        }
        .focusSection()
    }

    private var reauthBanner: some View {
        HStack {
            Label("Twitch session expired. Relink your account to refresh Following.", systemImage: "exclamationmark.triangle")
                .font(.callout)
            Spacer()
            Button("Relink", action: onRelink)
                .focused($focused, equals: .relink)
        }
        .padding(16)
        .background(.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
        .focusSection()
    }

    private func section(
        title: LocalizedStringKey,
        empty: LocalizedStringKey,
        state: TwitchSectionLoadState<TwitchStreamCardModel>,
        @ViewBuilder card: @escaping (TwitchStreamCardModel) -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title3.weight(.semibold))

            switch state {
            case .idle, .loading:
                skeletonRow
            case .empty:
                Text(empty)
                    .font(.callout)
                    .plozzForeground(.secondary)
            case .loaded(let items):
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 20) {
                        ForEach(items) { item in
                            card(item)
                                .frame(width: 360)
                        }
                    }
                }
                .focusSection()
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.orange)
            case .rateLimited:
                Label("Rate limited — try again shortly.", systemImage: "hourglass")
                    .font(.callout)
                    .plozzForeground(.secondary)
            case .unauthorized:
                Label("Session expired for this section.", systemImage: "person.crop.circle.badge.exclamationmark")
                    .font(.callout)
                    .plozzForeground(.secondary)
            case .offline:
                Label("You’re offline.", systemImage: "wifi.slash")
                    .font(.callout)
                    .plozzForeground(.secondary)
            }
        }
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Categories")
                .font(.title3.weight(.semibold))
            switch model.categories {
            case .idle, .loading:
                skeletonRow
            case .empty:
                Text("No categories")
                    .font(.callout)
                    .plozzForeground(.secondary)
            case .loaded(let items):
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 16) {
                        ForEach(items) { item in
                            Button {
                                model.focusedCategoryID = item.id
                                onSelectCategory(item)
                            } label: {
                                TwitchCategoryCardView(card: item)
                            }
                            .buttonStyle(.card)
                            .focused($focused, equals: .category(item.id))
                        }
                    }
                }
                .focusSection()
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.orange)
            case .rateLimited, .unauthorized, .offline:
                Label("Categories unavailable", systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .plozzForeground(.secondary)
            }
        }
    }

    private func streamButton(_ card: TwitchStreamCardModel) -> some View {
        Button {
            model.focusedStreamID = card.id
            onSelectStream(card)
        } label: {
            TwitchStreamCardView(card: card, cacheBust: model.lastRefreshAt.map { "\($0.timeIntervalSince1970)" })
        }
        .buttonStyle(.card)
        .focused($focused, equals: .stream(card.id))
    }

    private var skeletonRow: some View {
        HStack(spacing: 20) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.secondary.opacity(0.18))
                    .frame(width: 360, height: 220)
                    .redacted(reason: .placeholder)
            }
        }
        .accessibilityLabel("Loading")
    }
}

#Preview("Twitch catalog") {
    NavigationStack {
        TwitchCatalogView(
            model: TwitchCatalogModel(),
            needsReauthentication: true,
            onRefresh: {},
            onSelectStream: { _ in },
            onSelectCategory: { _ in },
            onOpenSearch: {},
            onRelink: {}
        )
    }
}
