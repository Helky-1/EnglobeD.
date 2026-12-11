#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreUI
import FeatureSearchCore

/// Global Englobed search: one field, independent Stremio / Live TV / Twitch sections.
public struct EnglobedSearchView: View {
    @State private var model: EnglobedGlobalSearchModel
    @FocusState private var fieldFocused: Bool
    @FocusState private var focusedBucket: EnglobedSearchBucket?
    @Environment(\.dismissSearch) private var dismissSearch

    private let onSelectMedia: (MediaItem) -> Void
    private let onSelectChannel: (EnglobedChannelSearchHit) -> Void
    private let onSelectTwitch: (EnglobedTwitchSearchHit) -> Void

    public init(
        model: EnglobedGlobalSearchModel,
        onSelectMedia: @escaping (MediaItem) -> Void,
        onSelectChannel: @escaping (EnglobedChannelSearchHit) -> Void = { _ in },
        onSelectTwitch: @escaping (EnglobedTwitchSearchHit) -> Void = { _ in }
    ) {
        _model = State(initialValue: model)
        self.onSelectMedia = onSelectMedia
        self.onSelectChannel = onSelectChannel
        self.onSelectTwitch = onSelectTwitch
    }

    public var body: some View {
        Group {
            if SearchPolicy.normalized(model.query).isEmpty {
                idlePlaceholder
            } else {
                resultsBody
            }
        }
        .searchable(
            text: $model.query,
            prompt: Text(
                "Movies, shows, channels, Twitch…",
                comment: "Prompt for the global Englobed search field."
            )
        )
        .task(id: model.query) {
            await model.search()
            if let first = model.firstNonEmptyBucket {
                focusedBucket = first
                fieldFocused = false
            }
        }
        .onExitCommand {
            focusedBucket = nil
            fieldFocused = true
            dismissSearch()
        }
    }

    private var idlePlaceholder: some View {
        PlozzEmptyStateView(
            LocalizedStringResource(
                "search.englobed.idle",
                defaultValue: "Search Stremio titles, Live TV channels, and Twitch.",
                comment: "Empty global search before the user types a query."
            )
        )
    }

    @ViewBuilder
    private var resultsBody: some View {
        let visible = model.sections.filter { section in
            switch section.phase {
            case .idle: return false
            case .empty: return false
            default: return true
            }
        }
        if visible.isEmpty, model.sections.allSatisfy({
            if case .empty = $0.phase { return true }
            if case .loaded = $0.phase { return $0.isEmpty }
            return false
        }) {
            PlozzEmptyStateView(
                LocalizedStringResource(
                    "search.englobed.noResults",
                    defaultValue: "No results. Try a different search.",
                    comment: "Shown when every Englobed search section is empty."
                )
            )
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 36) {
                    ForEach(model.sections) { section in
                        sectionView(section)
                    }
                }
                .padding(.horizontal, PlozzTheme.Metrics.screenPadding)
                .padding(.vertical, 28)
            }
        }
    }

    @ViewBuilder
    private func sectionView(_ section: EnglobedSearchSectionState) -> some View {
        switch section.phase {
        case .idle:
            EmptyView()
        case .loading:
            ProgressView(section.bucket.title)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .empty:
            EmptyView()
        case .failed(let message):
            VStack(alignment: .leading, spacing: 8) {
                Text(section.bucket.title).font(.title3.weight(.semibold))
                Text(verbatim: message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        case .loaded:
            if section.hasContent {
                VStack(alignment: .leading, spacing: 16) {
                    Text(section.bucket.title)
                        .font(.title3.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    switch section.bucket {
                    case .stremio:
                        ForEach(section.mediaItems) { item in
                            Button {
                                onSelectMedia(item)
                            } label: {
                                Text(verbatim: item.title)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .focused($focusedBucket, equals: .stremio)
                        }
                    case .liveTV:
                        ForEach(section.channels) { channel in
                            Button {
                                onSelectChannel(channel)
                            } label: {
                                HStack {
                                    Text(verbatim: channel.name)
                                    if let number = channel.number {
                                        Spacer(minLength: 12)
                                        Text(verbatim: number).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .focused($focusedBucket, equals: .liveTV)
                        }
                    case .twitch:
                        ForEach(section.twitchHits) { hit in
                            Button {
                                onSelectTwitch(hit)
                            } label: {
                                HStack {
                                    Text(verbatim: hit.title)
                                    if hit.isLive {
                                        Text("LIVE")
                                            .font(.caption.weight(.bold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .background(.red.opacity(0.85), in: Capsule())
                                            .accessibilityLabel(Text("Live"))
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .focused($focusedBucket, equals: .twitch)
                        }
                    }
                }
                .focusSection()
            }
        }
    }
}
#endif
