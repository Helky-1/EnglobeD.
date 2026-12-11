import Foundation

/// Authenticated Stremio user profile fields used by the account API.
public struct StremioUser: Codable, Sendable, Equatable, Hashable {
    public var id: String?
    public var email: String?
    public var avatar: String?
    public var fbId: String?
    public var appleId: String?
    public var premiumExpire: String?

    public init(
        id: String? = nil,
        email: String? = nil,
        avatar: String? = nil,
        fbId: String? = nil,
        appleId: String? = nil,
        premiumExpire: String? = nil
    ) {
        self.id = id
        self.email = email
        self.avatar = avatar
        self.fbId = fbId
        self.appleId = appleId
        self.premiumExpire = premiumExpire
    }

    /// True when the account was created via Facebook / Apple and has no password.
    public var isPasswordlessSocialAccount: Bool {
        fbId != nil || appleId != nil
    }
}

/// Session returned by a successful login. Never log `authKey` in clear text.
public struct StremioSession: Codable, Sendable, Equatable, CustomStringConvertible, CustomDebugStringConvertible {
    public var authKey: String
    public var user: StremioUser

    public init(authKey: String, user: StremioUser) {
        self.authKey = authKey
        self.user = user
    }

    public var description: String {
        "StremioSession(authKey: <redacted>, user.id: \(user.id ?? "nil"), user.email: \(user.email ?? "nil"))"
    }

    public var debugDescription: String { description }
}
