import CoreModels
import Foundation
import StremioKit

enum StremioErrorMapping {
    static func appError(from error: Error) -> AppError {
        if let app = error as? AppError { return app }
        if error is CancellationError { return .cancelled }
        guard let stremio = error as? StremioError else {
            return .unknown(String(describing: type(of: error)))
        }
        switch stremio {
        case .invalidCredentials, .passwordlessAccount, .accountHasNoPassword, .linkExpired:
            return .invalidCredentials
        case .sessionExpired:
            return .unauthorized
        case .linkPending, .cancelled:
            return .cancelled
        case .network, .timeout:
            return .serverUnreachable
        case .decoding, .invalidURL, .responseTooLarge, .addon:
            return .invalidResponse
        case .http(let status):
            return (status == 401 || status == 403) ? .unauthorized : .invalidResponse
        case .unexpectedStatus(let status):
            return (status == 401 || status == 403) ? .unauthorized : .invalidResponse
        case .server(let code, _):
            return (code == 401 || code == 403) ? .unauthorized : .invalidResponse
        }
    }
}

extension StremioError {
    /// User-facing copy for FeatureStremio. Never includes secrets.
    public var userFacingMessage: LocalizedStringResource {
        switch self {
        case .invalidCredentials:
            return LocalizedStringResource(
                "stremio.error.invalidCredentials",
                defaultValue: "Invalid Stremio email or password.",
                comment: "Stremio sign-in failed because email or password is wrong."
            )
        case .passwordlessAccount, .accountHasNoPassword:
            return LocalizedStringResource(
                "stremio.error.passwordless",
                defaultValue: "This Stremio account was created with Facebook or Apple and has no password. Sign in with the QR code, or set a password in Stremio web settings.",
                comment: "Stremio email login blocked for social-only accounts."
            )
        case .sessionExpired:
            return LocalizedStringResource(
                "stremio.error.sessionExpired",
                defaultValue: "Your Stremio session expired. Sign in again to continue.",
                comment: "Stremio authKey rejected; ask the user to reconnect."
            )
        case .linkPending:
            return LocalizedStringResource(
                "stremio.error.linkPending",
                defaultValue: "Waiting for confirmation in Stremio…",
                comment: "QR device-link still pending approval."
            )
        case .linkExpired:
            return LocalizedStringResource(
                "stremio.error.linkExpired",
                defaultValue: "This QR code expired. Generate a new code.",
                comment: "QR device-link code expired."
            )
        case .network, .timeout:
            return LocalizedStringResource(
                "stremio.error.network",
                defaultValue: "Couldn't reach Stremio. Check your connection and try again.",
                comment: "Stremio network failure."
            )
        case .decoding, .responseTooLarge:
            return LocalizedStringResource(
                "stremio.error.decoding",
                defaultValue: "Stremio returned an unexpected response. Try again later.",
                comment: "Stremio payload could not be decoded."
            )
        case .server, .http, .unexpectedStatus, .addon:
            return LocalizedStringResource(
                "stremio.error.server",
                defaultValue: "Stremio couldn't complete this request. Try again later.",
                comment: "Generic Stremio server/addon failure without secret details."
            )
        case .cancelled:
            return LocalizedStringResource(
                "stremio.error.cancelled",
                defaultValue: "Cancelled.",
                comment: "Stremio request cancelled."
            )
        case .invalidURL:
            return LocalizedStringResource(
                "stremio.error.invalidURL",
                defaultValue: "This Stremio addon address is invalid.",
                comment: "Addon transport URL is malformed."
            )
        }
    }
}
