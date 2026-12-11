import Foundation
import Observation
import TwitchKit

@MainActor
@Observable
public final class TwitchCategoryStreamsModel {
    public let category: TwitchCategoryCardModel
    public private(set) var streams: TwitchSectionLoadState<TwitchStreamCardModel> = .idle
    public var focusedStreamID: String?

    private let client: any TwitchBrowsingClient

    public init(
        category: TwitchCategoryCardModel,
        client: any TwitchBrowsingClient = LiveTwitchBrowsingClient()
    ) {
        self.category = category
        self.client = client
    }

    public func refresh(preserveSelection: Bool = true) async {
        let previous = focusedStreamID
        streams = .loading
        do {
            let items = try await client.streams(inGame: category.id, limit: 40)
            let cards = items.map(TwitchStreamCardModel.init)
            streams = cards.isEmpty ? .empty : .loaded(cards)
            if preserveSelection, let previous, cards.contains(where: { $0.id == previous }) {
                focusedStreamID = previous
            }
        } catch {
            if let twitch = error as? TwitchError, twitch == .unauthorized {
                streams = .unauthorized
            } else if (error as NSError).domain == NSURLErrorDomain {
                streams = .offline
            } else {
                streams = .failed((error as? LocalizedError)?.errorDescription ?? "Couldn't load streams.")
            }
        }
    }
}
