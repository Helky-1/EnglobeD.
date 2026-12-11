import Foundation

/// Challenge returned by `link.stremio.com` create.
public struct StremioLinkChallenge: Codable, Sendable, Equatable, Hashable {
    public var code: String
    public var link: String
    public var qrcode: String

    public init(code: String, link: String, qrcode: String) {
        self.code = code
        self.link = link
        self.qrcode = qrcode
    }

    /// Payload encoded into the QR image (usually the deep link).
    public var qrPayload: String { qrcode.isEmpty ? link : qrcode }

    /// Uppercased code for on-screen display.
    public var displayCode: String { code.uppercased() }
}

/// Auth key delivered once a device-link code is approved.
public struct StremioLinkAuthKey: Codable, Sendable, Equatable, Hashable, CustomStringConvertible, CustomDebugStringConvertible {
    public var authKey: String

    public init(authKey: String) {
        self.authKey = authKey
    }

    public var description: String { "StremioLinkAuthKey(authKey: <redacted>)" }
    public var debugDescription: String { description }
}

public enum StremioLinkPollResult: Sendable, Equatable {
    case pending
    case approved(StremioLinkAuthKey)
}
