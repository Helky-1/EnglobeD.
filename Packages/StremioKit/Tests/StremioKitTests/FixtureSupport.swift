import Foundation
import XCTest
@testable import StremioKit

enum FixtureSupport {
    static func data(named name: String) throws -> Data {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")
                ?? Bundle.module.url(forResource: name, withExtension: "json")
        )
        return try Data(contentsOf: url)
    }

    static func decode<T: Decodable>(_ type: T.Type, named name: String) throws -> T {
        try StremioJSON.decoder.decode(type, from: data(named: name))
    }
}

/// Configurable fake transport for deterministic unit tests.
actor FakeTransport: HTTPTransport {
    struct Handler: Sendable {
        var statusCode: Int
        var data: Data
        var delayNanoseconds: UInt64
        var headers: [String: String]

        init(
            statusCode: Int = 200,
            data: Data,
            delayNanoseconds: UInt64 = 0,
            headers: [String: String] = [:]
        ) {
            self.statusCode = statusCode
            self.data = data
            self.delayNanoseconds = delayNanoseconds
            self.headers = headers
        }
    }

    private var routes: [String: Handler]
    private(set) var requests: [HTTPRequest] = []

    init(routes: [String: Handler] = [:]) {
        self.routes = routes
    }

    func setHandler(for urlPrefix: String, handler: Handler) {
        routes[urlPrefix] = handler
    }

    func recordedRequests() -> [HTTPRequest] {
        requests
    }

    func perform(_ request: HTTPRequest) async throws -> HTTPResponse {
        try Task.checkCancellation()
        requests.append(request)
        let key = request.url.absoluteString
        let handler = routes.first(where: { key.hasPrefix($0.key) || key == $0.key })?.value
            ?? routes[key]
        guard let handler else {
            throw StremioError.network("No fake handler for \(key)")
        }
        if handler.delayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: handler.delayNanoseconds)
        }
        try Task.checkCancellation()
        return HTTPResponse(
            statusCode: handler.statusCode,
            data: handler.data,
            headers: handler.headers
        )
    }
}
