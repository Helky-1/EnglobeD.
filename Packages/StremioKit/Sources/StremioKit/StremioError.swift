import Foundation

/// Typed failures for account API and addon protocol clients.
public enum StremioError: Error, Sendable, Equatable {
    case invalidCredentials
    /// Account created via Facebook/Apple has no password for email login.
    case passwordlessAccount
    case sessionExpired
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
            return "This Stremio account was created with Facebook or Apple and has no password. Sign in with that provider, or set a password in Stremio web settings."
        case .sessionExpired:
            return "Stremio session expired."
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
