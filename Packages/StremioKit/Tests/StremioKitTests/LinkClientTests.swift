import XCTest
@testable import StremioKit

final class LinkClientTests: XCTestCase {
    func testCreateReturnsChallenge() async throws {
        let transport = FakeTransport(routes: [
            "https://link.stremio.com/api/v2/create": .init(data: try FixtureSupport.data(named: "link-create")),
        ])
        let client = StremioLinkClient(transport: transport)
        let challenge = try await client.create()
        XCTAssertEqual(challenge.code, "Ab12Cd")
        XCTAssertEqual(challenge.qrPayload, "https://link.stremio.com/Ab12Cd")
        XCTAssertEqual(challenge.displayCode, "AB12CD")
    }

    func testReadPendingMapsError101() async throws {
        let transport = FakeTransport(routes: [
            "https://link.stremio.com/api/v2/read": .init(data: try FixtureSupport.data(named: "link-pending")),
        ])
        let client = StremioLinkClient(transport: transport)
        let result = try await client.read(code: "Ab12Cd")
        XCTAssertEqual(result, .pending)
    }

    func testReadApprovedReturnsAuthKey() async throws {
        let transport = FakeTransport(routes: [
            "https://link.stremio.com/api/v2/read": .init(data: try FixtureSupport.data(named: "link-approved")),
        ])
        let client = StremioLinkClient(transport: transport)
        let result = try await client.read(code: "Ab12Cd")
        XCTAssertEqual(result, .approved(StremioLinkAuthKey(authKey: "link-approved-auth-key")))
    }

    func testReadExpired() async throws {
        let transport = FakeTransport(routes: [
            "https://link.stremio.com/api/v2/read": .init(data: try FixtureSupport.data(named: "link-expired")),
        ])
        let client = StremioLinkClient(transport: transport)
        do {
            _ = try await client.read(code: "gone")
            XCTFail("Expected linkExpired")
        } catch let error as StremioError {
            XCTAssertEqual(error, .linkExpired)
        }
    }

    func testSessionFromAuthKeyUsesGetUser() async throws {
        let transport = FakeTransport(routes: [
            "https://api.strem.io/api/getUser": .init(data: try FixtureSupport.data(named: "api-get-user")),
        ])
        let client = StremioAPIClient(transport: transport)
        let session = try await client.sessionFromAuthKey("link-approved-auth-key")
        XCTAssertEqual(session.authKey, "link-approved-auth-key")
        XCTAssertEqual(session.user.email, "qr@example.com")
        XCTAssertEqual(session.user.id, "user-link-1")
    }
}
