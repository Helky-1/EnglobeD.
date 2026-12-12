import Foundation
import StremioKit
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Configurable fake transport for ProviderStremio unit tests.
actor FakeStremioTransport: HTTPTransport {
    struct Handler: Sendable {
        var statusCode: Int
        var data: Data

        init(statusCode: Int = 200, data: Data) {
            self.statusCode = statusCode
            self.data = data
        }
    }

    private var routes: [String: Handler]
    private(set) var requests: [URLRequest] = []

    init(routes: [String: Handler] = [:]) {
        self.routes = routes
    }

    func setHandler(for urlPrefix: String, data: Data, statusCode: Int = 200) {
        routes[urlPrefix] = Handler(statusCode: statusCode, data: data)
    }

    func recordedRequests() -> [URLRequest] {
        requests
    }

    /// Compatibility shape for older tests that inspected `HTTPRequest`.
    func recordedHTTPRequests() -> [HTTPRequest] {
        requests.map { request in
            HTTPRequest(
                method: request.httpMethod ?? "GET",
                url: request.url ?? URL(string: "https://invalid.local")!,
                headers: [:],
                body: request.httpBody,
                timeout: request.timeoutInterval
            )
        }
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try Task.checkCancellation()
        requests.append(request)
        let key = request.url?.absoluteString ?? ""
        guard let handler = routes.first(where: { key.hasPrefix($0.key) || key.contains($0.key) })?.value else {
            throw StremioError.network(.badURL)
        }
        let response = HTTPURLResponse(
            url: request.url ?? URL(string: "https://invalid.local")!,
            statusCode: handler.statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: nil
        )!
        return (handler.data, response)
    }

    static func fixture(_ name: String) throws -> Data {
        let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")
            ?? Bundle.module.url(forResource: name, withExtension: "json")
        guard let url, let data = try? Data(contentsOf: url) else {
            throw StremioError.decoding("missing fixture \(name)")
        }
        return data
    }
}
