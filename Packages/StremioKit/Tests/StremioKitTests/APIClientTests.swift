import XCTest
@testable import StremioKit

final class APIClientTests: XCTestCase {
    func testLoginSuccessAndDoesNotRetainPassword() async throws {
        let loginData = try FixtureSupport.data(named: "api-login-success")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/login": .init(data: loginData),
        ])
        let client = StremioAPIClient(transport: transport)
        let session = try await client.login(email: "user@example.com", password: "secret-password")
        XCTAssertEqual(session.authKey, "secret-auth-key-value")
        XCTAssertEqual(session.user.email, "user@example.com")

        let requests = await transport.recordedRequests()
        let body = try XCTUnwrap(requests.first?.body)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["email"] as? String, "user@example.com")
        XCTAssertEqual(json["password"] as? String, "secret-password")
        // Password is only on the wire for this request; client holds no password property.
        XCTAssertFalse(String(describing: client).lowercased().contains("secret-password"))
    }

    func testInvalidCredentials() async throws {
        let data = try FixtureSupport.data(named: "api-error-credentials")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/login": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport)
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
        let client = StremioAPIClient(transport: transport)
        do {
            _ = try await client.addonCollectionGet(authKey: "expired")
            XCTFail("Expected error")
        } catch let error as StremioError {
            XCTAssertEqual(error, .sessionExpired)
        }
    }

    func testPasswordlessAccountError() async throws {
        let data = try FixtureSupport.data(named: "api-error-passwordless")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/login": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport)
        do {
            _ = try await client.login(email: "social@example.com", password: "unused")
            XCTFail("Expected error")
        } catch let error as StremioError {
            XCTAssertEqual(error, .passwordlessAccount)
        }
    }

    func testAddonCollectionGetLossy() async throws {
        let data = try FixtureSupport.data(named: "api-addons")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/addonCollectionGet": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport)
        let addons = try await client.addonCollectionGet(authKey: "key")
        XCTAssertEqual(addons.count, 1)
        XCTAssertEqual(addons[0].manifest.id, "com.linvo.cinemeta")
    }

    func testLibraryItems() async throws {
        let data = try FixtureSupport.data(named: "library-items")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/datastoreGet": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport)
        let items = try await client.libraryItems(authKey: "key")
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].id, "tt0111161")
    }

    func testTruncatedLoginResponse() async throws {
        let data = try FixtureSupport.data(named: "truncated")
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/login": .init(data: data),
        ])
        let client = StremioAPIClient(transport: transport)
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
}
