import CoreModels
import Foundation

/// Profile preference for Stremio stream picking (maps onto `PlaybackVersionSelectionMode`).
public enum StremioStreamSelectionPreference: String, Codable, Sendable, CaseIterable, Equatable {
    /// Always open the version picker (default for Stremio).
    case manual
    /// First `.directHTTP` stream in enabled-addon order.
    case automatic

    public init(versionSelectionMode: PlaybackVersionSelectionMode?) {
        switch versionSelectionMode {
        case .some(.serverOrder):
            self = .automatic
        default:
            self = .manual
        }
    }

    public var versionSelectionMode: PlaybackVersionSelectionMode {
        switch self {
        case .manual: return .askEveryTime
        case .automatic: return .serverOrder
        }
    }

    public var title: LocalizedStringResource {
        switch self {
        case .manual:
            return LocalizedStringResource(
                "stremio.streamSelection.manual",
                defaultValue: "Manual",
                comment: "Stremio settings: always ask which HTTP stream to play."
            )
        case .automatic:
            return LocalizedStringResource(
                "stremio.streamSelection.automatic",
                defaultValue: "Automatic",
                comment: "Stremio settings: pick the first playable HTTP stream from enabled addons."
            )
        }
    }
}
