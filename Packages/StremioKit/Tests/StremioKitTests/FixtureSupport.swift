import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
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
        var error: StremioError?

        init(
            statusCode: Int = 200,
            data: Data = Data(),
            delayNanoseconds: UInt64 = 0,
            headers: [String: String] = [:],
            error: StremioError? = nil
        ) {
            self.statusCode = statusCode
            self.data = data
            self.delayNanoseconds = delayNanoseconds
            self.headers = headers
            self.error = error
        }
    }

    private var routes: [String: Handler]
    private(set) var requests: [URLRequest] = []
    private(set) var activeCount = 0
    private(set) var maxActiveCount = 0

    init(routes: [String: Handler] = [:]) {
        self.routes = routes
    }

    func setHandler(for urlPrefix: String, handler: Handler) {
        routes[urlPrefix] = handler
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

    func peakActiveCount() -> Int { maxActiveCount }
    func currentActiveCount() -> Int { activeCount }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try Task.checkCancellation()
        requests.append(request)
        activeCount += 1
        maxActiveCount = max(maxActiveCount, activeCount)
        defer { activeCount -= 1 }

        let key = request.url?.absoluteString ?? ""
        let handler = routes.first(where: { key.hasPrefix($0.key) || key == $0.key })?.value
            ?? routes[key]
        guard let handler else {
            throw StremioError.network(.badURL)
        }
        if handler.delayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: handler.delayNanoseconds)
        }
        try Task.checkCancellation()
        if let error = handler.error {
            throw error
        }
        let response = HTTPURLResponse(
            url: request.url ?? URL(string: "https://invalid.local")!,
            statusCode: handler.statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: handler.headers
        )!
        return (handler.data, response)
    }
}
