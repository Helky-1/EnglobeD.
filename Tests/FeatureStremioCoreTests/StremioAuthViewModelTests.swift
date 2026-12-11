import CoreModels
import Foundation
import StremioKit
import XCTest
@testable import FeatureStremioCore

@MainActor
final class StremioAuthViewModelTests: XCTestCase {
    func testQRFlowApprovesAndRecoversAddons() async throws {
        let challenge = StremioLinkChallenge(
            code: "Ab12",
            link: "https://link.stremio.com/Ab12",
            qrcode: "https://link.stremio.com/Ab12"
        )
        let expectedSession = UserSession(
            server: MediaServer(
                id: "user-1",
                name: "Stremio",
                baseURL: URL(string: "https://api.strem.io/")!,
                provider: .stremio
            ),
            userID: "user-1",
            userName: "qr@example.com",
            deviceID: "device",
            accessToken: "auth-from-qr"
        )
        let gate = AsyncGate()
        var authenticated: UserSession?
        let model = StremioAuthViewModel(
            deviceID: "device",
            pollIntervalNanoseconds: 20_000_000,
            createLink: { challenge },
            pollLink: { code in
                XCTAssertEqual(code, "Ab12")
                await gate.wait()
                return StremioLinkAuthKey(authKey: "auth-from-qr")
            },
            completeLink: { authKey, deviceID in
                XCTAssertEqual(authKey, "auth-from-qr")
                XCTAssertEqual(deviceID, "device")
                let addon = AddonDescriptor(
                    transportUrl: "https://v3-cinemeta.strem.io/manifest.json",
                    manifest: AddonManifest(
                        id: "com.linvo.cinemeta",
                        name: "Cinemeta",
                        version: "3.0.0",
                        resources: [.name("catalog")],
                        types: ["movie"]
                    )
                )
                return (expectedSession, [addon])
            },
            onAuthenticated: { session in authenticated = session }
        )
        defer { model.cancel() }

        model.startLink()
        let createDeadline = ContinuousClock.now + .seconds(2)
        while model.challenge == nil, ContinuousClock.now < createDeadline {
            await Task.yield()
        }
        XCTAssertEqual(model.challenge?.code, "Ab12")
        XCTAssertTrue(model.isWaitingForLink)

        await gate.open()
        let doneDeadline = ContinuousClock.now + .seconds(3)
        while authenticated == nil, ContinuousClock.now < doneDeadline {
            await Task.yield()
        }
        XCTAssertEqual(authenticated?.accessToken, "auth-from-qr")
        XCTAssertEqual(model.recoveredAddonCount, 1)
        XCTAssertFalse(model.isWaitingForLink)
        XCTAssertFalse(model.isRecoveringAddons)
        XCTAssertNil(model.issue)
    }

    func testLinkExpirySurfacesMessage() async throws {
        let model = StremioAuthViewModel(
            deviceID: "device",
            linkLifetime: 0.01,
            pollIntervalNanoseconds: 5_000_000,
            createLink: {
                StremioLinkChallenge(code: "x", link: "https://link.stremio.com/x", qrcode: "https://link.stremio.com/x")
            },
            pollLink: { _ in nil },
            completeLink: { _, _ in
                XCTFail("Expired links must not complete")
                throw StremioError.linkExpired
            },
            onAuthenticated: { _ in XCTFail("Expired links must not authenticate") }
        )
        defer { model.cancel() }
        model.startLink()
        let deadline = ContinuousClock.now + .seconds(2)
        while model.issue == nil, ContinuousClock.now < deadline {
            await Task.yield()
        }
        XCTAssertEqual(model.issue, StremioError.linkExpired.userFacingMessage)
        XCTAssertFalse(model.isWaitingForLink)
    }

    func testEmailSignInStillWorks() async throws {
        var authenticated: UserSession?
        let model = StremioAuthViewModel(
            deviceID: "device",
            signIn: { email, password, deviceID in
                XCTAssertEqual(email, "a@b.c")
                XCTAssertEqual(password, "secret")
                XCTAssertEqual(deviceID, "device")
                return UserSession(
                    server: MediaServer(
                        id: "u",
                        name: "Stremio",
                        baseURL: URL(string: "https://api.strem.io/")!,
                        provider: .stremio
                    ),
                    userID: "u",
                    userName: email,
                    deviceID: deviceID,
                    accessToken: "token"
                )
            },
            createLink: {
                XCTFail("Email mode must not create a link")
                throw StremioError.cancelled
            },
            onAuthenticated: { authenticated = $0 }
        )
        defer { model.cancel() }
        model.selectMode(.account)
        model.email = "a@b.c"
        model.password = "secret"
        model.signInTapped()
        let deadline = ContinuousClock.now + .seconds(2)
        while authenticated == nil, ContinuousClock.now < deadline {
            await Task.yield()
        }
        XCTAssertEqual(authenticated?.accessToken, "token")
        XCTAssertNil(model.issue)
    }
}

/// Opens once so a pending poll can proceed.
private actor AsyncGate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func open() {
        isOpen = true
        let pending = waiters
        waiters.removeAll()
        for waiter in pending { waiter.resume() }
    }
}
