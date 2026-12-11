import Foundation

/// Challenge returned by Stremio's device-link service (`link.stremio.com`).
///
/// `qrcode` is the payload to encode (usually the same as `link`). Never log
/// secrets that later arrive via ``StremioLinkAuthKey``.
public struct StremioLinkChallenge: Codable, Sendable, Equatable {
    public var code: String
    public var link: String
    public var qrcode: String

    public init(code: String, link: String, qrcode: String) {
        self.code = code
        self.link = link
        self.qrcode = qrcode
    }

    /// Preferred string for on-screen QR rendering.
    public var qrPayload: String {
        let trimmed = qrcode.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return link
    }

    /// Short code shown next to the QR for manual entry.
    public var displayCode: String {
        code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }
}

/// Auth material returned once a link code is approved on another device.
public struct StremioLinkAuthKey: Codable, Sendable, Equatable {
    public var authKey: String

    public init(authKey: String) {
        self.authKey = authKey
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        authKey = try container.decode(String.self, forKey: .authKey)
    }

    private enum CodingKeys: String, CodingKey {
        case authKey
    }
}

/// Outcome of one poll against the link service.
public enum StremioLinkPollResult: Sendable, Equatable {
    /// Code still waiting for approval (server error 101).
    case pending
    /// Another device approved the link; carry the auth key forward.
    case approved(StremioLinkAuthKey)
}
