import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Maximum accepted HTTP response body size (20 MiB).
public let stremioMaxResponseBytes: Int = 20 * 1024 * 1024

/// Injected HTTP transport so every Stremio client stays testable with a fake.
public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

extension HTTPTransport {
    /// Sends `request`, enforces the response size limit, and maps cancellation.
    public func sendChecked(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try Task.checkCancellation()
        do {
            let (data, response) = try await send(request)
            try Task.checkCancellation()
            if data.count > stremioMaxResponseBytes {
                throw StremioError.responseTooLarge
            }
            return (data, response)
        } catch is CancellationError {
            throw StremioError.cancelled
        } catch let error as StremioError {
            throw error
        } catch let urlError as URLError {
            if urlError.code == .timedOut {
                throw StremioError.timeout
            }
            if urlError.code == .cancelled {
                throw StremioError.cancelled
            }
            throw StremioError.network(urlError.code)
        } catch {
            throw StremioError.network(.unknown)
        }
    }
}
