import CoreModels
import CoreNetworking
import CoreSecureStore
import Foundation
import StremioKit

/// Persists a Stremio cloud session in Keychain, keyed by Plozz profile.
///
/// The full `StremioSession` (including `authKey`) lives only in `SecureStore`.
/// Nothing secret is written to UserDefaults, files, or logs.
public struct StremioAccountStore: Sendable {
    private let secureStore: SecureStore
    private let servicePrefix: String

    public init(
        secureStore: SecureStore,
        servicePrefix: String = "com.englobed.stremio.session"
    ) {
        self.secureStore = secureStore
        self.servicePrefix = servicePrefix
    }

    #if canImport(Security)
    public init(servicePrefix: String = "com.englobed.stremio.session") {
        self.init(
            secureStore: KeychainStore(service: servicePrefix, userIndependent: true, fallbackToPerUser: true),
            servicePrefix: servicePrefix
        )
    }
    #endif

    public func save(_ session: StremioSession, profileID: String) throws {
        let trimmedProfile = profileID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedProfile.isEmpty else { throw AppError.invalidResponse }
        let authKey = session.authKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !authKey.isEmpty else { throw AppError.invalidCredentials }
        let payload = StoredSession(authKey: authKey, user: session.user)
        let data = try JSONEncoder().encode(payload)
        guard let encoded = String(data: data, encoding: .utf8) else {
            throw AppError.invalidResponse
        }
        try secureStore.setString(encoded, for: key(profileID: trimmedProfile))
        PlozzLog.auth.info("Saved Stremio session for profile")
    }

    public func load(profileID: String) -> StremioSession? {
        let trimmedProfile = profileID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedProfile.isEmpty,
              let raw = secureStore.string(for: key(profileID: trimmedProfile)),
              let data = raw.data(using: .utf8),
              let stored = try? JSONDecoder().decode(StoredSession.self, from: data),
              !stored.authKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return nil
        }
        return StremioSession(authKey: stored.authKey, user: stored.user)
    }

    public func clear(profileID: String) throws {
        let trimmedProfile = profileID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedProfile.isEmpty else { return }
        try secureStore.removeValue(for: key(profileID: trimmedProfile))
        PlozzLog.auth.info("Cleared Stremio session for profile")
    }

    private func key(profileID: String) -> String {
        "\(servicePrefix).\(profileID)"
    }

    private struct StoredSession: Codable, Sendable {
        var authKey: String
        var user: StremioUser
    }
}
