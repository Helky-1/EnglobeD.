import Foundation
import Observation
import TwitchKit

@MainActor
@Observable
public final class TwitchSearchModel {
    public var query = ""
    public private(set) var results: TwitchSectionLoadState<TwitchStreamCardModel> = .idle
    public private(set) var focusedStreamID: String?

    private let client: any TwitchBrowsingClient
    @ObservationIgnored private var generation = UUID()

    public init(client: any TwitchBrowsingClient = LiveTwitchBrowsingClient()) {
        self.client = client
    }

    public func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = .idle
            return
        }
        let current = UUID()
        generation = current
        results = .loading
        do {
            let streams = try await client.search(query: trimmed, limit: 30, liveOnly: false)
            guard generation == current else { return }
            let cards = streams.map(TwitchStreamCardModel.init)
            results = cards.isEmpty ? .empty : .loaded(cards)
            if let focusedStreamID, cards.contains(where: { $0.id == focusedStreamID }) {
                self.focusedStreamID = focusedStreamID
            }
        } catch {
            guard generation == current else { return }
            if let twitch = error as? TwitchError, twitch == .unauthorized {
                results = .unauthorized
            } else if (error as NSError).domain == NSURLErrorDomain {
                results = .offline
            } else {
                let message = (error as? LocalizedError)?.errorDescription ?? "Search failed."
                results = .failed(message)
            }
        }
    }

    public func cancel() {
        generation = UUID()
    }
}
