import Foundation

/// Typed failures for account API and addon protocol clients.
///
/// Messages are technical English for logs/diagnostics; user-facing copy is
/// produced by the app UI layer.
public enum StremioError: Error, Sendable, Equatable, LocalizedError {
    case invalidCredentials
    case sessionExpired
    /// Account created via Facebook/Apple has no password for email login.
    case accountHasNoPassword
    /// Compatibility name used by ProviderStremio / FeatureStremio.
    case passwordlessAccount
    case network(URLError.Code)
    case timeout
    case http(status: Int)
    /// Compatibility alias shape for older callers.
    case unexpectedStatus(Int)
    case decoding(context: String)
    case server(code: Int?, message: String)
    case invalidURL
    case responseTooLarge
    case cancelled
    case addon(id: String, underlying: String)
    /// Device-link code is waiting for approval on another device.
    case linkPending
    /// Device-link code expired or was revoked.
    case linkExpired

    public var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            return "Invalid Stremio email or password."
        case .sessionExpired:
            return "Stremio session expired."
        case .accountHasNoPassword, .passwordlessAccount:
            return "This Stremio account has no password (Facebook/Apple)."
        case .network(let code):
            return "Network error (\(code.rawValue))."
        case .timeout:
            return "Request timed out."
        case .http(let status), .unexpectedStatus(let status):
            return "HTTP status \(status)."
        case .decoding(let context):
            return "Decoding error: \(context)"
        case .server(let code, let message):
            let codePart = code.map { "\($0): " } ?? ""
            return "Stremio server error \(codePart)\(redactedMessage(message))"
        case .invalidURL:
            return "Invalid URL."
        case .responseTooLarge:
            return "Response exceeds 20 MiB limit."
        case .cancelled:
            return "Cancelled."
        case .addon(let id, let underlying):
            return "Addon \(id) failed: \(redactedMessage(underlying))"
        case .linkPending:
            return "Waiting for Stremio link approval."
        case .linkExpired:
            return "This Stremio link code expired."
        }
    }

    /// Strips likely secrets from server-provided text before surfacing it.
    private func redactedMessage(_ message: String) -> String {
        let patterns = ["authKey", "auth_key", "password", "token"]
        for pattern in patterns {
            if message.range(of: pattern, options: .caseInsensitive) != nil {
                return "<redacted server message>"
            }
        }
        return message
    }
}

extension StremioError {
    /// Builds a decoding error from a free-form context string.
    public static func decoding(_ context: String) -> StremioError {
        .decoding(context: context)
    }

    /// Builds an invalid-URL error (optionally remembering the raw value in context).
    public static func invalidURL(_ raw: String) -> StremioError {
        _ = raw
        return .invalidURL
    }

    /// Builds a network error from a free-form description.
    public static func network(_ message: String) -> StremioError {
        _ = message
        return .network(.unknown)
    }
}
