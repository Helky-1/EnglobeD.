import Foundation
import StremioKit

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
    private(set) var requests: [HTTPRequest] = []

    init(routes: [String: Handler] = [:]) {
        self.routes = routes
    }

    func setHandler(for urlPrefix: String, data: Data, statusCode: Int = 200) {
        routes[urlPrefix] = Handler(statusCode: statusCode, data: data)
    }

    func recordedRequests() -> [HTTPRequest] {
        requests
    }

    func perform(_ request: HTTPRequest) async throws -> HTTPResponse {
        try Task.checkCancellation()
        requests.append(request)
        let key = request.url.absoluteString
        guard let handler = routes.first(where: { key.hasPrefix($0.key) || key.contains($0.key) })?.value else {
            throw StremioError.network("No fake handler for \(key)")
        }
        return HTTPResponse(statusCode: handler.statusCode, data: handler.data)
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
