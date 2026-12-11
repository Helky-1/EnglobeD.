import Foundation
import TwitchKit

public enum TwitchCatalogSectionKind: String, Sendable, CaseIterable, Identifiable {
    case following
    case recommended
    case trending
    case categories

    public var id: String { rawValue }
}

public enum TwitchSectionLoadState<Item: Equatable & Sendable>: Equatable, Sendable {
    case idle
    case loading
    case loaded([Item])
    case empty
    case failed(String)
    case rateLimited(retryAfter: TimeInterval?)
    case unauthorized
    case offline

    public var items: [Item] {
        if case .loaded(let items) = self { return items }
        return []
    }

    public var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }
}

public struct TwitchStreamCardModel: Identifiable, Equatable, Sendable, Hashable {
    public let id: String
    public let login: String
    public let displayName: String
    public let title: String
    public let gameName: String?
    public let language: String?
    public let viewerCount: Int
    public let thumbnailTemplate: String?
    public let isLive: Bool

    public init(stream: TwitchStreamDTO) {
        id = stream.id.isEmpty ? stream.userLogin : stream.id
        login = stream.userLogin
        displayName = stream.userName
        title = stream.title
        gameName = stream.gameName
        language = stream.language
        viewerCount = stream.viewerCount ?? 0
        thumbnailTemplate = stream.thumbnailURL
        isLive = stream.isLive
    }

    public func thumbnailURL(width: Int = 640, height: Int = 360, cacheBust: String? = nil) -> URL? {
        TwitchStreamDTO(
            id: id,
            userID: id,
            userLogin: login,
            userName: displayName,
            title: title,
            viewerCount: viewerCount,
            language: language,
            thumbnailURL: thumbnailTemplate
        ).thumbnail(width: min(max(width, 160), 1280), height: min(max(height, 90), 720), cacheBust: cacheBust)
    }

    public var accessibilityLabel: String {
        let viewers = TwitchViewerFormatting.format(viewerCount)
        let category = gameName ?? ""
        if category.isEmpty {
            return "\(displayName), \(viewers) viewers"
        }
        return "\(displayName), \(viewers) viewers, \(category)"
    }
}

public struct TwitchCategoryCardModel: Identifiable, Equatable, Sendable, Hashable {
    public let id: String
    public let name: String
    public let boxArtTemplate: String?

    public init(game: TwitchGameDTO) {
        id = game.id
        name = game.name
        boxArtTemplate = game.boxArtURL
    }

    public func boxArtURL(width: Int = 285, height: Int = 380) -> URL? {
        guard let template = boxArtTemplate else { return nil }
        let filled = template
            .replacingOccurrences(of: "{width}", with: "\(width)")
            .replacingOccurrences(of: "{height}", with: "\(height)")
        return URL(string: filled)
    }
}
