import CoreSecureStore
import StremioKit
import XCTest
@testable import FeatureStremioCore

final class StremioAccountStoreTests: XCTestCase {
    func testSaveLoadClearAreProfileScoped() throws {
        let memory = InMemorySecureStore()
        let store = StremioAccountStore(secureStore: memory)
        let session = StremioSession(
            authKey: "secret-auth-key",
            user: StremioUser(id: "u1", email: "a@example.com")
        )
        try store.save(session, profileID: "profile-a")
        XCTAssertEqual(store.load(profileID: "profile-a")?.user.email, "a@example.com")
        XCTAssertNil(store.load(profileID: "profile-b"))
        XCTAssertEqual(store.load(profileID: "profile-a")?.authKey, "secret-auth-key")

        try store.clear(profileID: "profile-a")
        XCTAssertNil(store.load(profileID: "profile-a"))
    }

    func testDescriptionRedactsAuthKey() {
        let session = StremioSession(
            authKey: "secret-auth-key",
            user: StremioUser(id: "u1", email: "a@example.com")
        )
        let description = String(describing: session)
        XCTAssertFalse(description.contains("secret-auth-key"))
        XCTAssertTrue(description.contains("<redacted>"))
    }
}

@MainActor
final class StremioAccountControllerTests: XCTestCase {
    func testRestoreAndSignOutClearSession() async throws {
        let memory = InMemorySecureStore()
        let store = StremioAccountStore(secureStore: memory)
        let session = StremioSession(
            authKey: "auth",
            user: StremioUser(id: "u1", email: "a@example.com")
        )
        try store.save(session, profileID: "p1")
        let controller = StremioAccountController(
            profileID: "p1",
            store: store,
            fetchAddons: { _, _ in [] },
            signOutRemote: { _ in }
        )
        controller.restoreOnLaunch()
        XCTAssertEqual(controller.phase, .signedIn(session.user))
        await controller.signOut(remote: true)
        XCTAssertEqual(controller.phase, .signedOut)
        XCTAssertNil(store.load(profileID: "p1"))
    }

    func testSessionExpiredKeepsBrowsingFlag() async throws {
        let memory = InMemorySecureStore()
        let store = StremioAccountStore(secureStore: memory)
        let controller = StremioAccountController(
            profileID: "p1",
            store: store,
            fetchAddons: { _, _ in throw StremioError.sessionExpired },
            signOutRemote: { _ in }
        )
        try controller.applySignedIn(
            StremioSession(authKey: "auth", user: StremioUser(id: "u1", email: "a@example.com"))
        )
        // Allow refresh task to observe expiry.
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(controller.phase, .sessionExpired)
        XCTAssertTrue(controller.phase.isUsableForBrowsing)
        XCTAssertTrue(controller.phase.showsReconnectBanner)
    }
}
