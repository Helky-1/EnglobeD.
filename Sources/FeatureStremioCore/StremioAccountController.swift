import CoreModels
import CoreNetworking
import Foundation
import Observation
import ProviderStremio
import StremioKit

/// Profile-scoped Stremio account lifecycle: restore, refresh addons, expire, sign out.
@MainActor
@Observable
public final class StremioAccountController {
    public private(set) var phase: StremioSessionPhase = .signedOut
    public private(set) var session: StremioSession?
    public private(set) var addons: [AddonDescriptor] = []
    public private(set) var isRefreshingAddons = false

    public let profileID: String
    private let store: StremioAccountStore
    private let fetchAddons: @Sendable (String, Bool) async throws -> [AddonDescriptor]
    private let signOutRemote: @Sendable (String) async throws -> Void
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()

    public init(
        profileID: String,
        store: StremioAccountStore,
        fetchAddons: @escaping @Sendable (String, Bool) async throws -> [AddonDescriptor] = {
            authKey, refresh in
            try await StremioProvider.fetchAddons(authKey: authKey, refresh: refresh)
        },
        signOutRemote: @escaping @Sendable (String) async throws -> Void = { authKey in
            try await StremioProvider.signOut(authKey: authKey)
        }
    ) {
        self.profileID = profileID
        self.store = store
        self.fetchAddons = fetchAddons
        self.signOutRemote = signOutRemote
    }

    /// Silent restore from Keychain, then cancellable addon refresh.
    public func restoreOnLaunch() {
        cancelRefresh()
        if let restored = store.load(profileID: profileID) {
            session = restored
            phase = .signedIn(restored.user)
            refreshAddons(force: true)
        } else {
            session = nil
            addons = []
            phase = .signedOut
        }
    }

    public func applySignedIn(_ session: StremioSession) throws {
        try store.save(session, profileID: profileID)
        self.session = session
        phase = .signedIn(session.user)
        refreshAddons(force: true)
    }

    public func markSessionExpired() {
        guard session != nil else { return }
        phase = .sessionExpired
        PlozzLog.auth.error("Stremio session expired for profile")
    }

    public func noteFailure(_ error: StremioError) {
        if error == .sessionExpired {
            markSessionExpired()
            return
        }
        phase = .failed(error)
    }

    public func refreshAddons(force: Bool) {
        guard let authKey = session?.authKey else { return }
        cancelRefresh()
        let current = generation
        isRefreshingAddons = true
        refreshTask = Task { [weak self] in
            guard let self else { return }
            do {
                let remote = try await self.fetchAddons(authKey, force)
                try Task.checkCancellation()
                guard self.generation == current else { return }
                self.addons = remote
                if case .sessionExpired = self.phase {
                    // Keep the reconnect banner; browsing of already-loaded data continues.
                } else if let user = self.session?.user {
                    self.phase = .signedIn(user)
                }
            } catch {
                guard self.generation == current, !Task.isCancelled else { return }
                if let stremio = error as? StremioError, stremio == .sessionExpired {
                    self.markSessionExpired()
                } else if let mapped = error as? AppError, mapped == .unauthorized {
                    self.markSessionExpired()
                } else {
                    PlozzLog.auth.error("Stremio addon refresh failed")
                }
            }
            if self.generation == current {
                self.isRefreshingAddons = false
            }
        }
    }

    public func signOut(remote: Bool = true) async {
        cancelRefresh()
        let authKey = session?.authKey
        session = nil
        addons = []
        phase = .signedOut
        do {
            try store.clear(profileID: profileID)
        } catch {
            PlozzLog.auth.error("Could not clear Stremio Keychain session")
        }
        if remote, let authKey {
            do {
                try await signOutRemote(authKey)
            } catch {
                PlozzLog.auth.error("Stremio remote sign-out failed")
            }
        }
    }

    /// Clears Keychain state when a Plozz profile is deleted.
    public func clearForDeletedProfile() throws {
        cancelRefresh()
        session = nil
        addons = []
        phase = .signedOut
        try store.clear(profileID: profileID)
    }

    public func cancelRefresh() {
        generation = UUID()
        refreshTask?.cancel()
        refreshTask = nil
        isRefreshingAddons = false
    }
}
