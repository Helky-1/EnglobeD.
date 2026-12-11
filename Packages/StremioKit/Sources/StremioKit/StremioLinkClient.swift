import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - Undocumented device-link API
//
// Mirrors stremio-core's `LinkRequest` against https://link.stremio.com/api/v2/.
// Create returns a short code + QR payload; Read returns pending (error 101)
// until another device approves, then an authKey.

/// Client for Stremio's QR / device-link endpoints.
public actor StremioLinkClient {
    public static let defaultBaseURL = URL(string: "https://link.stremio.com/api/v2/")!

    private let transport: any HTTPTransport
    private let baseURL: URL

    public init(
        transport: any HTTPTransport = URLSessionTransport(),
        baseURL: URL = StremioLinkClient.defaultBaseURL
    ) {
        self.transport = transport
        self.baseURL = baseURL
    }

    /// Starts a new device-link challenge.
    public func create() async throws -> StremioLinkChallenge {
        try Task.checkCancellation()
        let data = try await get(path: "create", queryItems: [
            URLQueryItem(name: "type", value: "Create"),
        ])
        return try decodeAPIResult(StremioLinkChallenge.self, from: data)
    }

    /// Polls whether `code` has been approved. Returns `.pending` for error 101.
    public func read(code: String) async throws -> StremioLinkPollResult {
        try Task.checkCancellation()
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { throw StremioError.invalidURL("empty link code") }
        let data = try await get(path: "read", queryItems: [
            URLQueryItem(name: "type", value: "Read"),
            URLQueryItem(name: "code", value: normalized),
        ])
        if let pending = try? mapPending(data) {
            return pending
        }
        let auth = try decodeAPIResult(StremioLinkAuthKey.self, from: data)
        let key = auth.authKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw StremioError.decoding("link authKey missing") }
        return .approved(StremioLinkAuthKey(authKey: key))
    }

    // MARK: - Private

    private struct APIErrorBody: Decodable, Sendable {
        var message: String
        var code: Int
    }

    private struct ResultEnvelope<T: Decodable>: Decodable {
        let result: T
    }

    private struct ErrorEnvelope: Decodable {
        let error: APIErrorBody
    }

    private func get(path: String, queryItems: [URLQueryItem]) async throws -> Data {
        try Task.checkCancellation()
        guard var components = URLComponents(
            url: baseURL.appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        ) else {
            throw StremioError.invalidURL(baseURL.absoluteString)
        }
        components.queryItems = queryItems
        guard let url = components.url else {
            throw StremioError.invalidURL(path)
        }
        let request = HTTPRequest(
            method: "GET",
            url: url,
            headers: ["Accept": "application/json"],
            timeout: 12
        )
        do {
            let response = try await transport.perform(request)
            try Task.checkCancellation()
            // Link API may return 200 with an error envelope for pending codes.
            if !(200..<300).contains(response.statusCode) {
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
            return try StremioJSON.decoder.decode(ResultEnvelope<T>.self, from: data).result
        } catch let error as StremioError {
            throw error
        } catch {
            throw StremioError.decoding(error.localizedDescription)
        }
    }

    private func mapPending(_ data: Data) throws -> StremioLinkPollResult? {
        guard let envelope = try? StremioJSON.decoder.decode(ErrorEnvelope.self, from: data) else {
            return nil
        }
        // stremio-core / web clients treat 101 as "still waiting".
        if envelope.error.code == 101 {
            return .pending
        }
        throw mapServerError(code: envelope.error.code, message: envelope.error.message)
    }

    private func mapErrorEnvelope(_ data: Data) throws -> StremioError? {
        guard let envelope = try? StremioJSON.decoder.decode(ErrorEnvelope.self, from: data) else {
            return nil
        }
        if envelope.error.code == 101 {
            return .linkPending
        }
        return mapServerError(code: envelope.error.code, message: envelope.error.message)
    }

    private func mapServerError(code: Int, message: String) -> StremioError {
        let lowered = message.lowercased()
        if code == 101 || lowered.contains("pending") || lowered.contains("not authorized") {
            return .linkPending
        }
        if lowered.contains("expired") || lowered.contains("not found") || code == 404 {
            return .linkExpired
        }
        return .server(code: code, message: message)
    }
}
