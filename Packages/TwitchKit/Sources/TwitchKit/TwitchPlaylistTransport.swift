import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Transport injectable pour sonder les masters proxy (tests = faux transport).
public protocol TwitchPlaylistTransporting: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

public struct URLSessionPlaylistTransport: TwitchPlaylistTransporting {
    private let session: URLSession

    public init(session: URLSession) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request)
    }
}
