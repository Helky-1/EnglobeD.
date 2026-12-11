import CoreUI
import FeatureTwitchCore
import SwiftUI

public struct TwitchCategoryStreamsView: View {
    @State var model: TwitchCategoryStreamsModel
    var onSelect: (TwitchStreamCardModel) -> Void

    @FocusState private var focused: String?

    public var body: some View {
        Group {
            switch model.streams {
            case .idle, .loading:
                ProgressView("Loading streams…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .empty:
                ContentUnavailableView("No live streams", systemImage: "play.slash")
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
                            .focused($focused, equals: card.id)
                        }
                    }
                    .padding(PlozzTheme.Metrics.screenPadding)
                }
                .focusSection()
            case .failed(let message):
                ContentUnavailableView(message, systemImage: "exclamationmark.triangle")
            case .rateLimited:
                ContentUnavailableView("Rate limited", systemImage: "hourglass")
            case .unauthorized:
                ContentUnavailableView("Session expired", systemImage: "person.crop.circle.badge.exclamationmark")
            case .offline:
                ContentUnavailableView("You’re offline", systemImage: "wifi.slash")
            }
        }
        .navigationTitle(model.category.name)
        .background { SettingsPageBackground() }
        .task { await model.refresh(preserveSelection: true) }
        .defaultFocus($focused, model.focusedStreamID ?? model.streams.items.first?.id)
        .onAppear { focused = model.focusedStreamID ?? model.streams.items.first?.id }
    }
}
