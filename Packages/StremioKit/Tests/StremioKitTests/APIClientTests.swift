import XCTest
@testable import StremioKit

final class APIClientTests: XCTestCase {
    func testLoginSuccessAndDoesNotRetainPassword() async throws {
        let loginData = try FixtureSupport.data(named: "api-login-success")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/login": .init(data: loginData),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        let session = try await client.login(email: "user@example.com", password: "secret-password")
        XCTAssertEqual(session.authKey, "secret-auth-key-value")
        XCTAssertEqual(session.user.email, "user@example.com")

        let requests = await transport.recordedRequests()
        let body = try XCTUnwrap(requests.first?.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["type"] as? String, "Login")
        XCTAssertEqual(json["email"] as? String, "user@example.com")
        XCTAssertEqual(json["password"] as? String, "secret-password")
        XCTAssertFalse(String(describing: client).lowercased().contains("secret-password"))
    }

    func testInvalidCredentials() async throws {
        let data = try FixtureSupport.data(named: "api-error-credentials")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/login": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        do {
            _ = try await client.login(email: "a@b.c", password: "x")
            XCTFail("Expected error")
        } catch let error as StremioError {
            XCTAssertEqual(error, .invalidCredentials)
        }
    }

    func testSessionExpired() async throws {
        let data = try FixtureSupport.data(named: "api-error-session")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/addonCollectionGet": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        do {
            _ = try await client.addonCollectionGet(authKey: "expired")
            XCTFail("Expected error")
        } catch let error as StremioError {
            XCTAssertEqual(error, .sessionExpired)
        }
    }

    func testAccountHasNoPasswordError() async throws {
        let data = try FixtureSupport.data(named: "api-error-passwordless")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/login": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        do {
            _ = try await client.login(email: "social@example.com", password: "unused")
            XCTFail("Expected error")
        } catch let error as StremioError {
            XCTAssertEqual(error, .accountHasNoPassword)
            XCTAssertFalse(String(describing: error).contains("unused"))
            XCTAssertFalse((error.errorDescription ?? "").contains("unused"))
        }
    }

    func testLoginDoesNotRetryOn5xx() async throws {
        let transport = SequencingTransport(responses: [
            .http(status: 503, data: Data()),
            .http(status: 200, data: try FixtureSupport.data(named: "api-login-success")),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        do {
            _ = try await client.login(email: "a", password: "b")
            XCTFail("login should not retry through 503")
        } catch let error as StremioError {
            XCTAssertEqual(error, .http(status: 503))
        }
        let loginRequests = await transport.requestCount()
        XCTAssertEqual(loginRequests, 1)
    }

    func testRetryOnceOn5xxForAddonCollection() async throws {
        let transport = SequencingTransport(responses: [
            .http(status: 503, data: Data()),
            .http(status: 200, data: try FixtureSupport.data(named: "api-addons")),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        let addons = try await client.addonCollectionGet(authKey: "key")
        XCTAssertEqual(addons.count, 1)
        let addonRequests = await transport.requestCount()
        XCTAssertEqual(addonRequests, 2)
    }

    func testNoRetryOn4xx() async throws {
        let transport = SequencingTransport(responses: [
            .http(status: 404, data: Data()),
            .http(status: 200, data: try FixtureSupport.data(named: "api-addons")),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        do {
            _ = try await client.addonCollectionGet(authKey: "key")
            XCTFail("Expected 404")
        } catch let error as StremioError {
            XCTAssertEqual(error, .http(status: 404))
        }
        let notFoundRequests = await transport.requestCount()
        XCTAssertEqual(notFoundRequests, 1)
    }

    func testAddonCollectionGetLossy() async throws {
        let data = try FixtureSupport.data(named: "api-addons")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/addonCollectionGet": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        let addons = try await client.addonCollectionGet(authKey: "key")
        XCTAssertEqual(addons.count, 1)
        XCTAssertEqual(addons[0].manifest.id, "com.linvo.cinemeta")
    }

    func testLibraryItems() async throws {
        let data = try FixtureSupport.data(named: "library-items")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/datastoreGet": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        let items = try await client.libraryItems(authKey: "key")
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].id, "tt0111161")
    }

    func testTruncatedLoginResponse() async throws {
        let data = try FixtureSupport.data(named: "truncated")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/login": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        do {
            _ = try await client.login(email: "a@b.c", password: "x")
            XCTFail("Expected decoding error")
        } catch let error as StremioError {
            if case .decoding = error {
                // expected
            } else {
                XCTFail("Unexpected \(error)")
            }
        }
    }

    func testSessionRedaction() throws {
        let session = StremioSession(
            authKey: "super-secret-auth-key",
            user: StremioUser(id: "1", email: "user@example.com")
        )
        let description = String(describing: session)
        let debug = String(reflecting: session)
        XCTAssertFalse(description.contains("super-secret-auth-key"))
        XCTAssertFalse(debug.contains("super-secret-auth-key"))
        XCTAssertTrue(description.contains("<redacted>"))
    }

    func testResponseTooLarge() async throws {
        let huge = Data(repeating: 0x61, count: stremioMaxResponseBytes + 1)
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/login": .init(data: huge),
        ])
        let client = StremioAPIClient(transport: transport, retryDelayNanoseconds: 1)
        do {
            _ = try await client.login(email: "a", password: "b")
            XCTFail("Expected responseTooLarge")
        } catch let error as StremioError {
            XCTAssertEqual(error, .responseTooLarge)
        }
    }
}

actor SequencingTransport: HTTPTransport {
    enum Response: Sendable {
        case http(status: Int, data: Data)
        case failure(StremioError)
    }

    private var responses: [Response]
    private(set) var count = 0
    private(set) var active = 0

    init(responses: [Response]) {
        self.responses = responses
    }

    func requestCount() -> Int { count }
    func activeCount() -> Int { active }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        active += 1
        defer { active -= 1 }
        count += 1
        guard !responses.isEmpty else {
            throw StremioError.network(.unknown)
        }
        let next = responses.removeFirst()
        switch next {
        case .http(let status, let data):
            let response = HTTPURLResponse(
                url: request.url ?? URL(string: "https://invalid.local")!,
                statusCode: status,
                httpVersion: "HTTP/1.1",
                headerFields: nil
            )!
            return (data, response)
        case .failure(let error):
            throw error
        }
    }
}
