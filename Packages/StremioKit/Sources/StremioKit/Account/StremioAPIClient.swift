import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - Undocumented account API
//
// The Stremio cloud account API at https://api.strem.io/api/ is used by the
// official clients. It is not publicly documented and may change without
// notice. Request shapes below mirror open-source `stremio-core`. Keep all
// account HTTP traffic in this file so callers stay insulated from protocol churn.

/// Client for Stremio's cloud account / datastore endpoints.
public actor StremioAPIClient {
    public static let defaultBaseURL = URL(string: "https://api.strem.io/api/")!

    private let transport: any HTTPTransport
    private let baseURL: URL
    private let logger: any StremioLogger
    private let retryDelayNanoseconds: UInt64

    public init(
        transport: any HTTPTransport = URLSessionTransport(),
        baseURL: URL = StremioAPIClient.defaultBaseURL,
        logger: any StremioLogger = NoOpStremioLogger(),
        retryDelayNanoseconds: UInt64 = 500_000_000
    ) {
        self.transport = transport
        self.baseURL = baseURL
        self.logger = logger
        self.retryDelayNanoseconds = retryDelayNanoseconds
    }

    /// Email/password login. Passwords are never stored, logged, or put in errors.
    public func login(email: String, password: String) async throws -> StremioSession {
        try Task.checkCancellation()
        let body = StremioAPIRequests.LoginBody(email: email, password: password)
        // No retry on login failures (including network) per policy for credentials.
        let data = try await post(path: "login", body: body, allowRetry: false)
        let auth = try decodeAPIResult(StremioAPIRequests.AuthPayload.self, from: data)
        return StremioSession(authKey: auth.authKey, user: auth.user)
    }

    public func logout(session: StremioSession) async throws {
        try await logout(authKey: session.authKey)
    }

    public func logout(authKey: String) async throws {
        try Task.checkCancellation()
        let body = StremioAPIRequests.LogoutBody(authKey: authKey)
        let data = try await post(path: "logout", body: body, allowRetry: true)
        _ = try decodeAPIResult(StremioAPIRequests.SuccessPayload.self, from: data)
    }

    public func addons(session: StremioSession) async throws -> [AddonDescriptor] {
        try await addonCollectionGet(authKey: session.authKey, update: true)
    }

    public func addonCollectionGet(
        authKey: String,
        update: Bool = true
    ) async throws -> [AddonDescriptor] {
        try Task.checkCancellation()
        let body = StremioAPIRequests.AddonCollectionGetBody(authKey: authKey, update: update)
        let data = try await post(path: "addonCollectionGet", body: body, allowRetry: true)
        return try decodeAPIResult(StremioAPIRequests.AddonCollectionPayload.self, from: data).addons
    }

    public func libraryItems(session: StremioSession) async throws -> [LibraryItem] {
        try await libraryItems(authKey: session.authKey)
    }

    public func libraryItems(authKey: String) async throws -> [LibraryItem] {
        try Task.checkCancellation()
        let body = StremioAPIRequests.DatastoreGetBody(
            authKey: authKey,
            collection: "libraryItem",
            ids: [],
            all: true
        )
        let data = try await post(path: "datastoreGet", body: body, allowRetry: true)
        return try decodeAPIResult(LossyArray<LibraryItem>.self, from: data).elements
    }

    public func putLibraryItems(session: StremioSession, _ items: [LibraryItem]) async throws {
        try await putLibraryItems(authKey: session.authKey, items)
    }

    public func putLibraryItems(authKey: String, _ items: [LibraryItem]) async throws {
        try Task.checkCancellation()
        let body = StremioAPIRequests.DatastorePutBody(
            authKey: authKey,
            collection: "libraryItem",
            changes: items
        )
        let data = try await post(path: "datastorePut", body: body, allowRetry: true)
        _ = try decodeAPIResult(StremioAPIRequests.SuccessPayload.self, from: data)
    }

    /// Completes a device-link / token handshake into a full session.
    public func loginWithToken(_ token: String) async throws -> StremioSession {
        try Task.checkCancellation()
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw StremioError.invalidCredentials }
        let body = StremioAPIRequests.LoginWithTokenBody(token: trimmed)
        let data = try await post(path: "loginWithToken", body: body, allowRetry: false)
        let auth = try decodeAPIResult(StremioAPIRequests.AuthPayload.self, from: data)
        return StremioSession(authKey: auth.authKey, user: auth.user)
    }

    /// Loads the user profile for an existing `authKey` (e.g. after QR approval).
    public func getUser(authKey: String) async throws -> StremioUser {
        try Task.checkCancellation()
        let trimmed = authKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw StremioError.sessionExpired }
        let body = StremioAPIRequests.GetUserBody(authKey: trimmed)
        let data = try await post(path: "getUser", body: body, allowRetry: true)
        if let wrapped = try? decodeAPIResult(StremioAPIRequests.UserPayload.self, from: data) {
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
            return try await loginWithToken(trimmed)
        }
    }

    // MARK: - Private

    private func post<Body: Encodable>(
        path: String,
        body: Body,
        allowRetry: Bool
    ) async throws -> Data {
        try Task.checkCancellation()
        let url = baseURL.appendingPathComponent(path)
        let encoded: Data
        do {
            encoded = try StremioJSON.encoder.encode(body)
        } catch {
            throw StremioError.decoding(context: "request encode failed")
        }

        var attempt = 0
        var lastError: StremioError?
        while attempt < (allowRetry ? 2 : 1) {
            attempt += 1
            do {
                var request = URLRequest(url: url, timeoutInterval: 15)
                request.httpMethod = "POST"
                request.httpBody = encoded
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue("application/json", forHTTPHeaderField: "Accept")

                let (data, response) = try await transport.sendChecked(request)
                let status = response.statusCode
                if (200..<300).contains(status) {
                    return data
                }
                if let mapped = try? mapErrorEnvelope(data) {
                    // Never retry 4xx / mapped API errors.
                    throw mapped
                }
                if allowRetry, attempt == 1, (500..<600).contains(status) {
                    lastError = .http(status: status)
                    logger.warning("Stremio API \(path) returned \(status); retrying once")
                    try await Task.sleep(nanoseconds: retryDelayNanoseconds)
                    continue
                }
                throw StremioError.http(status: status)
            } catch is CancellationError {
                throw StremioError.cancelled
            } catch let error as StremioError {
                if allowRetry, attempt == 1, isRetryable(error) {
                    lastError = error
                    logger.warning("Stremio API \(path) transient failure; retrying once")
                    try await Task.sleep(nanoseconds: retryDelayNanoseconds)
                    continue
                }
                throw error
            } catch {
                let mapped = StremioError.network(.unknown)
                if allowRetry, attempt == 1 {
                    lastError = mapped
                    try await Task.sleep(nanoseconds: retryDelayNanoseconds)
                    continue
                }
                throw mapped
            }
        }
        throw lastError ?? StremioError.network(.unknown)
    }

    private func isRetryable(_ error: StremioError) -> Bool {
        switch error {
        case .network, .timeout:
            return true
        case .http(let status):
            return (500..<600).contains(status)
        default:
            return false
        }
    }

    private func decodeAPIResult<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        if let error = try? mapErrorEnvelope(data) {
            throw error
        }
        do {
            return try StremioJSON.decoder.decode(StremioAPIRequests.ResultEnvelope<T>.self, from: data).result
        } catch let error as StremioError {
            throw error
        } catch {
            throw StremioError.decoding(context: "response decode failed")
        }
    }

    private func mapErrorEnvelope(_ data: Data) throws -> StremioError? {
        guard let envelope = try? StremioJSON.decoder.decode(
            StremioAPIRequests.ErrorEnvelope.self,
            from: data
        ) else {
            return nil
        }
        return mapServerError(code: envelope.error.code, message: envelope.error.message)
    }

    private func mapServerError(code: Int?, message: String) -> StremioError {
        let lowered = message.lowercased()
        // Never put credentials / authKey into the returned error.
        if lowered.contains("facebook") || lowered.contains("apple")
            || lowered.contains("no password") || lowered.contains("passwordless")
            || lowered.contains("social login")
        {
            // Prefer the Prompt 3A name; `passwordlessAccount` remains for older switches.
            return .accountHasNoPassword
        }
        if code == 1 || lowered.contains("wrong password") || lowered.contains("invalid")
            || lowered.contains("incorrect") || lowered.contains("credentials")
        {
            return .invalidCredentials
        }
        if code == 2 || lowered.contains("session") || lowered.contains("unauthorized")
            || lowered.contains("expired") || lowered.contains("not logged")
        {
            return .sessionExpired
        }
        // Never include authKey / password material in the message we keep.
        return .server(code: code, message: message)
    }
}

