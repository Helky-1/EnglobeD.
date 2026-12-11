import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - Undocumented device-link API
//
// Mirrors stremio-core's `LinkRequest` against https://link.stremio.com/api/v2/.
// Preserved alongside Prompt 3A account client for QR sign-in already wired in-app.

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

    public func create() async throws -> StremioLinkChallenge {
        try Task.checkCancellation()
        let data = try await get(path: "create", queryItems: [
            URLQueryItem(name: "type", value: "Create"),
        ])
        return try decodeAPIResult(StremioLinkChallenge.self, from: data)
    }

    public func read(code: String) async throws -> StremioLinkPollResult {
        try Task.checkCancellation()
        let normalized = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { throw StremioError.invalidURL }
        let data = try await get(path: "read", queryItems: [
            URLQueryItem(name: "type", value: "Read"),
            URLQueryItem(name: "code", value: normalized),
        ])
        if let pending = try? mapPending(data) {
            return pending
        }
        let auth = try decodeAPIResult(StremioLinkAuthKey.self, from: data)
        let key = auth.authKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw StremioError.decoding(context: "link authKey missing") }
        return .approved(StremioLinkAuthKey(authKey: key))
    }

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
            throw StremioError.invalidURL
        }
        components.queryItems = queryItems
        guard let url = components.url else {
            throw StremioError.invalidURL
        }
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await transport.sendChecked(request)
            if !(200..<300).contains(response.statusCode) {
                if let mapped = try? mapErrorEnvelope(data) {
                    throw mapped
                }
                throw StremioError.http(status: response.statusCode)
            }
            return data
        } catch is CancellationError {
            throw StremioError.cancelled
        } catch let error as StremioError {
            throw error
        } catch {
            throw StremioError.network(.unknown)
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
            throw StremioError.decoding(context: "link response decode failed")
        }
    }

    private func mapPending(_ data: Data) throws -> StremioLinkPollResult? {
        guard let envelope = try? StremioJSON.decoder.decode(ErrorEnvelope.self, from: data) else {
            return nil
        }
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
