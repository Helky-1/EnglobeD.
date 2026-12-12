import Foundation
import XCTest
import CoreModels
import CoreNetworking

@testable import FeatureAuthCore

@MainActor
final class ServerAddressesTests: XCTestCase {
    private func account(_ provider: ProviderKind = .iptv) -> Account {
        Account(
            id: "account", server: MediaServer(id: "server", name: "Home",
                baseURL: URL(string: "https://original.test/base")!, provider: provider),
            userID: "user:profile", userName: "Viewer", deviceID: "device"
        )
    }

    func testAddIsUnsupportedForEnglobedSources() async throws {
        for provider in [ProviderKind.iptv, .stremio, .twitch] {
            let saved = account(provider)
            let store = AccountStore(secureStore: InMemorySecureStore())
            try store.add(saved, token: "existing-credential")
            let http = AddressVerificationHTTP(provider: provider)
            let model = ServerAddressesModel(
                account: saved, store: store, http: http,
                isAuthorized: { true }, onChanged: { XCTFail("Must not mutate addresses") }
            )
            model.address = "http://192.168.1.50:8096/alternate"
            await model.add()
            XCTAssertNotNil(model.errorMessage)
            XCTAssertEqual(store.loadAccounts(), [saved])
            XCTAssertNil(store.loadAccounts().first?.server.alternateConnectionURLs)
            let requests = await http.requests
            XCTAssertTrue(requests.isEmpty)
        }
    }

    func testPairingCompletionStaysUnsupported() async throws {
        let saved = account(.twitch)
        let store = AccountStore(secureStore: InMemorySecureStore())
        try store.add(saved, token: "original-login")
        let http = AddressVerificationHTTP(provider: .twitch)
        let model = ServerAddressesModel(
            account: saved, store: store, http: http,
            isAuthorized: { true }, onChanged: { XCTFail("Must not mutate addresses") }
        )
        let verified = UserSession(
            server: saved.server,
            userID: saved.userID,
            userName: saved.userName,
            deviceID: saved.deviceID,
            accessToken: "verification-access"
        )
        await model.completePairing(verified)
        XCTAssertNotNil(model.errorMessage)
        XCTAssertNil(model.pairingServer)
        XCTAssertEqual(store.loadAccounts(), [saved])
        XCTAssertEqual(store.token(for: saved.id), "original-login")
        let requests = await http.requests
        XCTAssertTrue(requests.isEmpty)
    }

    func testRemovedOrConcurrentlyChangedAccountCannotBeOverwritten() throws {
        let saved = account()
        let store = AccountStore(secureStore: InMemorySecureStore())
        try store.add(saved, token: "original")
        let first = URL(string: "https://first.test")!
        try store.updateServerAddresses(expected: saved, alternatives: [first])
        XCTAssertThrowsError(try store.updateServerAddresses(expected: saved, alternatives: []))
        XCTAssertEqual(store.loadAccounts().first?.server.alternateConnectionURLs, [first])
        try store.remove(id: saved.id)
        XCTAssertThrowsError(try store.updateServerAddresses(expected: saved, alternatives: [first]))
        XCTAssertTrue(store.loadAccounts().isEmpty)
    }

    func testAddressValidationRejectsCredentialsQueriesFragmentsAndNonHTTP() throws {
        for raw in [
            "https://user:password@server.test", "https://server.test?token=test",
            "https://server.test#fragment", "ftp://server.test", "file:///tmp/server",
            "https://server.test:0", "https://server.test/../elsewhere"
        ] {
            XCTAssertThrowsError(try ServerAddressesModel.normalizedAddress(raw, provider: .iptv), raw)
        }
        XCTAssertEqual(
            try ServerAddressesModel.normalizedAddress("192.168.1.50", provider: .twitch).absoluteString,
            "http://192.168.1.50:8096"
        )
    }

    func testOldMetadataDecodesAndApprovedAliasesStayOutOfSync() throws {
        let original = account()
        var object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(original.server)) as? [String: Any]
        )
        object.removeValue(forKey: "alternateConnectionURLs")
        let restored = try JSONDecoder().decode(
            MediaServer.self, from: JSONSerialization.data(withJSONObject: object)
        )
        XCTAssertNil(restored.alternateConnectionURLs)
        var updated = original
        updated.server.alternateConnectionURLs = [URL(string: "http://192.168.1.50:8096")!]
        XCTAssertEqual(SyncedAccountDescriptor(account: updated), SyncedAccountDescriptor(account: original))
    }

    func testRemoveClearsStoredAlternativesWithoutNetwork() throws {
        let saved = account()
        let store = AccountStore(secureStore: InMemorySecureStore())
        try store.add(saved, token: "original")
        let first = URL(string: "https://first.test")!
        try store.updateServerAddresses(expected: saved, alternatives: [first])
        var accountWithAlt = try XCTUnwrap(store.loadAccounts().first)
        var changes = 0
        let model = ServerAddressesModel(
            account: accountWithAlt, store: store,
            http: AddressVerificationHTTP(provider: .iptv),
            isAuthorized: { true }, onChanged: { changes += 1 }
        )
        model.remove(first)
        XCTAssertNil(store.loadAccounts().first?.server.alternateConnectionURLs)
        XCTAssertEqual(changes, 1)
    }
}

private actor AddressVerificationHTTP: HTTPClient {
    let provider: ProviderKind
    let serverID: String
    let hold: Bool
    let fails: Bool
    private var pending: CheckedContinuation<Void, Never>?
    private var observer: CheckedContinuation<Void, Never>?
    var requests: [Endpoint] = []
    init(provider: ProviderKind, serverID: String = "server", hold: Bool = false, fails: Bool = false) {
        self.provider = provider
        self.serverID = serverID
        self.hold = hold
        self.fails = fails
    }

    func waitUntilRequested() async {
        if pending != nil { return }
        await withCheckedContinuation { observer = $0 }
    }

    func release() {
        pending?.resume()
        pending = nil
    }

    func send(_ endpoint: Endpoint, baseURL: URL) async throws -> (Data, HTTPURLResponse) {
        requests.append(endpoint)
        if hold {
            await withCheckedContinuation {
                pending = $0
                observer?.resume()
                observer = nil
            }
        }
        if fails { throw AppError.serverUnreachable }
        let object: [String: Any] = provider == .iptv
            ? ["MediaContainer": ["machineIdentifier": serverID]] : ["Id": serverID]
        return (
            try JSONSerialization.data(withJSONObject: object),
            HTTPURLResponse(url: baseURL, statusCode: 200, httpVersion: nil, headerFields: nil)!
        )
    }
}
