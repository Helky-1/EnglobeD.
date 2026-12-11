import Foundation

/// Typed failures for account API and addon protocol clients.
public enum StremioError: Error, Sendable, Equatable {
    case invalidCredentials
    /// Account created via Facebook/Apple has no password for email login.
    case passwordlessAccount
    case sessionExpired
    /// Device-link code is waiting for approval on another device.
    case linkPending
    /// Device-link code expired or was revoked; create a new challenge.
    case linkExpired
    case network(String)
    case decoding(String)
    case server(code: Int, message: String)
    case cancelled
    case invalidURL(String)
    case unexpectedStatus(Int)

    public var errorDescription: String {
        switch self {
        case .invalidCredentials:
            return "Invalid Stremio email or password."
        case .passwordlessAccount:
            return "This Stremio account was created with Facebook or Apple and has no password. Sign in with the QR code, or set a password in Stremio web settings."
        case .sessionExpired:
            return "Stremio session expired."
        case .linkPending:
            return "Waiting for Stremio link approval."
        case .linkExpired:
            return "This Stremio link code expired. Generate a new code."
        case .network(let message):
            return "Network error: \(message)"
        case .decoding(let message):
            return "Decoding error: \(message)"
        case .server(let code, let message):
            return "Stremio server error \(code): \(message)"
        case .cancelled:
            return "Cancelled."
        case .invalidURL(let value):
            return "Invalid URL: \(value)"
        case .unexpectedStatus(let code):
            return "Unexpected HTTP status \(code)."
        }
    }
}
