import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - Undocumented account API
//
// The Stremio cloud account API at https://api.strem.io/api/ is not officially
// documented. Request shapes below mirror the open-source `stremio-core`
// client and may change without notice. Keep all account HTTP traffic in this
// file so callers stay insulated from protocol churn.

/// Client for Stremio's cloud account / datastore endpoints.
public actor StremioAPIClient {
    public static let defaultBaseURL = URL(string: "https://api.strem.io/api/")!

    private let transport: any HTTPTransport
    private let baseURL: URL

    public init(
        transport: any HTTPTransport = URLSessionTransport(),
        baseURL: URL = StremioAPIClient.defaultBaseURL
    ) {
        self.transport = transport
        self.baseURL = baseURL
    }

    /// Email/password login. Passwords are never stored on this client.
    public func login(email: String, password: String) async throws -> StremioSession {
        try Task.checkCancellation()
        // Body shape follows stremio-core's Auth/Login serialization.
        let body: [String: Any] = [
            "type": "Login",
            "email": email,
            "password": password,
            "facebook": false,
        ]
        let data = try await post(path: "login", jsonObject: body)
        let auth = try decodeAPIResult(AuthPayload.self, from: data)
        let session = StremioSession(authKey: auth.authKey, user: auth.user)
        if session.user.isPasswordlessSocialAccount {
            // Defensive: a password login should not return a social-only user,
            // but surface the UI-actionable error if the server does.
            throw StremioError.passwordlessAccount
        }
        return session
    }

    public func logout(authKey: String) async throws {
        try Task.checkCancellation()
        let body: [String: Any] = [
            "type": "Logout",
            "authKey": authKey,
        ]
        let data = try await post(path: "logout", jsonObject: body)
        _ = try decodeAPIResult(SuccessPayload.self, from: data)
    }

    /// Completes a device-link / token handshake into a full session.
    public func loginWithToken(_ token: String) async throws -> StremioSession {
        try Task.checkCancellation()
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw StremioError.invalidCredentials }
        let body: [String: Any] = [
            "type": "LoginWithToken",
            "token": trimmed,
        ]
        let data = try await post(path: "loginWithToken", jsonObject: body)
        let auth = try decodeAPIResult(AuthPayload.self, from: data)
        return StremioSession(authKey: auth.authKey, user: auth.user)
    }

    /// Loads the user profile for an existing `authKey` (e.g. after QR approval).
    public func getUser(authKey: String) async throws -> StremioUser {
        try Task.checkCancellation()
        let trimmed = authKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw StremioError.sessionExpired }
        let body: [String: Any] = [
            "type": "GetUser",
            "authKey": trimmed,
        ]
        let data = try await post(path: "getUser", jsonObject: body)
        // Some envelopes nest `{ user: … }`; others return the user object directly.
        if let wrapped = try? decodeAPIResult(UserPayload.self, from: data) {
            return wrapped.user
        }
        return try decodeAPIResult(StremioUser.self, from: data)
    }

    /// Builds a session from a link-approved auth key by resolving the user profile.
    public func sessionFromAuthKey(_ authKey: String) async throws -> StremioSession {
        let trimmed = authKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw StremioError.sessionExpired }
        do {
            let user = try await getUser(authKey: trimmed)
            return StremioSession(authKey: trimmed, user: user)
        } catch {
            // Fallback used by some Stremio clients when GetUser is unavailable.
            return try await loginWithToken(trimmed)
        }
    }

    public func addonCollectionGet(
        authKey: String,
        update: Bool = true
    ) async throws -> [AddonDescriptor] {
        try Task.checkCancellation()
        let body: [String: Any] = [
            "type": "AddonCollectionGet",
            "authKey": authKey,
            "update": update,
        ]
        let data = try await post(path: "addonCollectionGet", jsonObject: body)
        let response = try decodeAPIResult(AddonCollectionPayload.self, from: data)
        return response.addons
    }

    public func libraryItems(authKey: String) async throws -> [LibraryItem] {
        try Task.checkCancellation()
        let body: [String: Any] = [
            "authKey": authKey,
            "collection": "libraryItem",
            "ids": [String](),
            "all": true,
        ]
        let data = try await post(path: "datastoreGet", jsonObject: body)
        return try decodeAPIResult(LossyArray<LibraryItem>.self, from: data).elements
    }

    public func putLibraryItems(authKey: String, _ items: [LibraryItem]) async throws {
        try Task.checkCancellation()
        let encodedItems = try items.map { item -> Any in
            let data = try StremioJSON.encoder.encode(item)
            return try JSONSerialization.jsonObject(with: data)
        }
        let body: [String: Any] = [
            "authKey": authKey,
            "collection": "libraryItem",
            "changes": encodedItems,
        ]
        let data = try await post(path: "datastorePut", jsonObject: body)
        _ = try decodeAPIResult(SuccessPayload.self, from: data)
    }

    // MARK: - Private

    private struct AuthPayload: Decodable, Sendable {
        var authKey: String
        var user: StremioUser
    }

    private struct UserPayload: Decodable, Sendable {
        var user: StremioUser
    }

    private struct SuccessPayload: Decodable, Sendable {
        var success: Bool?
    }

    private struct AddonCollectionPayload: Decodable, Sendable {
        var addons: [AddonDescriptor]

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            addons = try container.decodeLossyArray(AddonDescriptor.self, forKey: .addons)
        }

        private enum CodingKeys: String, CodingKey {
            case addons
        }
    }

    private struct APIErrorBody: Decodable, Sendable {
        var message: String
        var code: Int
    }

    private func post(path: String, jsonObject: [String: Any]) async throws -> Data {
        try Task.checkCancellation()
        let url = baseURL.appendingPathComponent(path)
        let body: Data
        do {
            body = try JSONSerialization.data(withJSONObject: jsonObject, options: [])
        } catch {
            throw StremioError.decoding(error.localizedDescription)
        }
        let request = HTTPRequest(
            method: "POST",
            url: url,
            headers: [
                "Content-Type": "application/json",
                "Accept": "application/json",
            ],
            body: body,
            timeout: 15
        )
        do {
            let response = try await transport.perform(request)
            try Task.checkCancellation()
            guard (200..<300).contains(response.statusCode) else {
                if let mapped = try? mapErrorEnvelope(response.data) {
                    throw mapped
                }
                throw StremioError.unexpectedStatus(response.statusCode)
            }
            return response.data
        } catch is CancellationError {
            throw StremioError.cancelled
        } catch let error as StremioError {
            throw error
        } catch {
            throw StremioError.network(error.localizedDescription)
        }
    }

    private func decodeAPIResult<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        if let error = try? mapErrorEnvelope(data) {
            throw error
        }
        do {
            let envelope = try StremioJSON.decoder.decode(ResultEnvelope<T>.self, from: data)
            return envelope.result
        } catch let error as StremioError {
            throw error
        } catch {
            // Truncated / malformed payloads surface as decoding failures.
            throw StremioError.decoding(error.localizedDescription)
        }
    }

    private struct ResultEnvelope<T: Decodable>: Decodable {
        let result: T
    }

    private func mapErrorEnvelope(_ data: Data) throws -> StremioError? {
        struct ErrorEnvelope: Decodable {
            let error: APIErrorBody
        }
        guard let envelope = try? StremioJSON.decoder.decode(ErrorEnvelope.self, from: data) else {
            return nil
        }
        return mapServerError(code: envelope.error.code, message: envelope.error.message)
    }

    private func mapServerError(code: Int, message: String) -> StremioError {
        let lowered = message.lowercased()
        if lowered.contains("facebook") || lowered.contains("apple")
            || lowered.contains("no password") || lowered.contains("passwordless")
            || lowered.contains("social login")
        {
            return .passwordlessAccount
        }
        if code == 1 || lowered.contains("wrong password") || lowered.contains("invalid")
            || lowered.contains("incorrect") || lowered.contains("credentials")
        {
            return .invalidCredentials
        }
        if code == 2 || lowered.contains("session") || lowered.contains("auth")
            || lowered.contains("unauthorized") || lowered.contains("expired")
        {
            return .sessionExpired
        }
        return .server(code: code, message: message)
    }
}
