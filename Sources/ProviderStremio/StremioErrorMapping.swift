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
        case .invalidCredentials:
            return .invalidCredentials
        case .passwordlessAccount:
            return .invalidCredentials
        case .sessionExpired:
            return .unauthorized
        case .linkPending:
            return .cancelled
        case .linkExpired:
            return .invalidCredentials
        case .cancelled:
            return .cancelled
        case .network:
            return .serverUnreachable
        case .decoding, .invalidURL:
            return .invalidResponse
        case .server(let code, _) where code == 401 || code == 403:
            return .unauthorized
        case .server, .unexpectedStatus:
            return .invalidResponse
        }
    }
}

extension StremioError {
    /// User-facing copy for FeatureStremio. Never includes secrets.
    public var userFacingMessage: LocalizedStringResource {
        switch self {
        case .invalidCredentials:
            return "Invalid Stremio email or password."
        case .passwordlessAccount:
            return "This Stremio account was created with Facebook or Apple and has no password. Sign in with the QR code, or set a password in Stremio web settings."
        case .sessionExpired:
            return "Your Stremio session expired. Sign in again to continue."
        case .linkPending:
            return "Waiting for confirmation in Stremio…"
        case .linkExpired:
            return "This QR code expired. Generate a new code."
        case .network:
            return "Couldn't reach Stremio. Check your connection and try again."
        case .decoding:
            return "Stremio returned an unexpected response. Try again later."
        case .server:
            return "Stremio couldn't complete this request. Try again later."
        case .cancelled:
            return "Cancelled."
        case .invalidURL:
            return "This Stremio addon address is invalid."
        case .unexpectedStatus:
            return "Couldn't reach Stremio. Try again later."
        }
    }
}
