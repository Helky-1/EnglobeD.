import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Default `URLSession`-backed transport for Stremio HTTP traffic.
public struct URLSessionTransport: HTTPTransport, Sendable {
    public static let defaultUserAgent = "Englobed/1.0 (tvOS)"

    private let session: URLSession
    private let defaultUserAgent: String

    public init(
        session: URLSession? = nil,
        defaultUserAgent: String = URLSessionTransport.defaultUserAgent
    ) {
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.waitsForConnectivity = false
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            configuration.httpAdditionalHeaders = [
                "Accept-Encoding": "gzip, deflate",
                "User-Agent": defaultUserAgent,
            ]
            self.session = URLSession(configuration: configuration)
        }
        self.defaultUserAgent = defaultUserAgent
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var mutable = request
        if mutable.value(forHTTPHeaderField: "User-Agent") == nil {
            mutable.setValue(defaultUserAgent, forHTTPHeaderField: "User-Agent")
        }
        if mutable.value(forHTTPHeaderField: "Accept-Encoding") == nil {
            mutable.setValue("gzip, deflate", forHTTPHeaderField: "Accept-Encoding")
        }
        let (data, response) = try await session.data(for: mutable)
        guard let http = response as? HTTPURLResponse else {
            throw StremioError.network(.badServerResponse)
        }
        return (data, http)
    }
}
