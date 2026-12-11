import CoreModels
import Foundation
import StremioKit

/// Observable account phase for Stremio, scoped per Plozz profile.
public enum StremioSessionPhase: Equatable, Sendable {
    case signedOut
    case signingIn
    case signedIn(StremioUser)
    case sessionExpired
    case failed(StremioError)

    public var isUsableForBrowsing: Bool {
        switch self {
        case .signedIn, .sessionExpired:
            return true
        case .signedOut, .signingIn, .failed:
            return false
        }
    }

    public var showsReconnectBanner: Bool {
        if case .sessionExpired = self { return true }
        return false
    }
}
