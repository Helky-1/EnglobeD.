import CoreUI
import FeatureTwitchCore
import SwiftUI

public struct TwitchSearchView: View {
    @Bindable var model: TwitchSearchModel
    var onSelect: (TwitchStreamCardModel) -> Void

    @FocusState private var focused: FocusID?
    @State private var submitToken = UUID()
    private enum FocusID: Hashable {
        case field, result(String), emptyRefresh
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            TextField("Search channels or streams", text: $model.query)
                .focused($focused, equals: .field)
                .onSubmit { submitToken = UUID() }

            switch model.results {
            case .idle:
                Text("Type a channel or game name.")
                    .font(.callout)
                    .plozzForeground(.secondary)
            case .loading:
                ProgressView("Searching…")
            case .empty:
                ContentUnavailableView("No results", systemImage: "magnifyingglass")
            case .loaded(let items):
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 20)], spacing: 20) {
                        ForEach(items) { card in
                            Button {
                                model.focusedStreamID = card.id
                                onSelect(card)
                            } label: {
                                TwitchStreamCardView(card: card)
                            }
                            .buttonStyle(.card)
                            .focused($focused, equals: .result(card.id))
                        }
                    }
                    .padding(.bottom, 24)
                }
                .focusSection()
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            case .rateLimited, .unauthorized, .offline:
                Label("Search unavailable", systemImage: "wifi.slash")
                    .plozzForeground(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(PlozzTheme.Metrics.screenPadding)
        .navigationTitle("Search")
        .background { SettingsPageBackground() }
        .defaultFocus($focused, .field)
        .task(id: model.query) {
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            await model.search()
        }
        .task(id: submitToken) {
            await model.search()
        }
        .onDisappear { model.cancel() }
    }
}

#Preview("Twitch search") {
    NavigationStack {
        TwitchSearchView(model: TwitchSearchModel(), onSelect: { _ in })
    }
}
