import Foundation
import Observation
import CoreModels
import CoreUI
import FeatureAuthCore

/// Legacy Plex Home-user facet — stubbed while server providers are removed.
@MainActor
@Observable
public final class PlexHomeUsersModel {
    public struct PendingPlexUserSelection: Equatable, Identifiable, Sendable {
        public let accountID: String
        public let serverName: String
        public let users: [PlexHomeUser]
        public let applyToAccountIDs: [String]
        public let isFirstRun: Bool
        public let id: UUID
        public var existingUserIDs: Set<String> { [] }

        public init(
            accountID: String,
            serverName: String,
            users: [PlexHomeUser],
            isFirstRun: Bool,
            applyToAccountIDs: [String]? = nil,
            id: UUID = UUID()
        ) {
            self.id = id
            self.accountID = accountID
            self.serverName = serverName
            self.users = users
            self.isFirstRun = isFirstRun
            self.applyToAccountIDs = applyToAccountIDs ?? [accountID]
        }
    }

    public struct PlexPINRequest: Identifiable, Equatable, Sendable {
        public let id: String
        public let accountID: String
        public let homeUserID: String
        public let homeUserName: String
        public let homeUserAvatarURL: String?

        public init(
            id: String,
            accountID: String,
            homeUserID: String,
            homeUserName: String,
            homeUserAvatarURL: String? = nil
        ) {
            self.id = id
            self.accountID = accountID
            self.homeUserID = homeUserID
            self.homeUserName = homeUserName
            self.homeUserAvatarURL = homeUserAvatarURL
        }
    }

    public private(set) var pendingPlexPINRequest: PlexPINRequest?
    public private(set) var plexPINError: LocalizedStringResource?
    public private(set) var isSubmittingPlexPIN = false
    public private(set) var plexPINEntryAvailability: PINEntryAvailability = .unavailable
    public private(set) var plexIdentityGeneration = 0
    public private(set) var pendingPlexUserSelection: PendingPlexUserSelection?
    public let plexDiscoverTokens = PlexDiscoverTokenBox()
    public private(set) var automaticallySignIn: Bool
    public private(set) var automaticSignInError: LocalizedStringResource?

  @ObservationIgnored private let accountsProviders: AccountsProvidersModel
  @ObservationIgnored private let profilesModel: ProfilesModel
  @ObservationIgnored private let switchProfile: @MainActor (String) -> Void
  @ObservationIgnored private let onIdentityChanged: @MainActor () -> Void
  @ObservationIgnored private var didAttemptAutomaticSignIn = false

    public init(
        accountsProviders: AccountsProvidersModel,
        profilesModel: ProfilesModel,
        plexHomeUserTokenCache: PlexHomeUserTokenCache = .makeDefault(),
        automaticSignInStore: AutomaticSignInStore = .makeDefault(),
        offlineSignInStore: OfflinePlexSignInStore = .makeDefault(),
        runtimeFeatureFlags: RuntimeFeatureFlags = .buildDefault,
        switchProfile: @escaping @MainActor (String) -> Void,
        onIdentityChanged: @escaping @MainActor () -> Void = {}
    ) {
        self.accountsProviders = accountsProviders
        self.profilesModel = profilesModel
        _ = plexHomeUserTokenCache
        _ = offlineSignInStore
        _ = runtimeFeatureFlags
        self.automaticallySignIn = automaticSignInStore.isEnabled
        self.switchProfile = switchProfile
        self.onIdentityChanged = onIdentityChanged
    }

    public func restoreAutomaticSignInAtLaunch() -> Bool {
        guard !didAttemptAutomaticSignIn else { return false }
        didAttemptAutomaticSignIn = true
        return false
    }

    public func isAutomaticallySignedIn(_ profile: Profile) -> Bool { false }

    public func setAutomaticallySignIn(_ enabled: Bool, profileIsUnlocked: Bool) {
        automaticallySignIn = enabled && profileIsUnlocked
    }

    public func beginExplicitProfileActivation() {}
    public func suspendProfileAccessForForeground() {}
    public func resumeProfileAccessAfterForegroundSelection() {}

    public func resolvedToken(for accountID: String) -> String? { nil }

    public func recoverViewerSelectionAfterSignIn(accountID: String) {}

    public func hasResolvedWatchMutationIdentity(forAccountID accountID: String) -> Bool { true }

    public func effectiveCredentialRevision(for account: Account) -> CredentialRevision {
        account.credentialRevision
    }

    public enum OnboardingRoute {
        case restored
        case libraries([String])
        case choose(PendingPlexUserSelection)
    }

    public func stagedSetupAccounts(matching refs: [String: String], for id: String) -> [Account] { [] }

    public func beginOnboarding(accountIDs: [String], forNewProfile: Bool = false, id: UUID = UUID()) -> UUID {
        clearUserSelection()
        return id
    }

    public func ownsOnboardingRequest(_ id: UUID) -> Bool { false }

    public func prepareOnboarding(
        _ id: UUID, isFirstRun: Bool, requiresHomeSelection: Bool = false
    ) async throws -> OnboardingRoute {
        .restored
    }

    @discardableResult
    public func presentPreparedUserSelection(_ selection: PendingPlexUserSelection) -> Bool {
        pendingPlexUserSelection = selection
        return true
    }

    public func importOnboardingProfiles() -> PlexHomeProfileImportResult { .failed }

    public func importedOnboardingProfileID(for user: PlexHomeUser) -> String? { nil }

    public func selectOnboardingUser(_ user: PlexHomeUser, addAllProfiles: Bool) -> Bool { false }

    public func plexHomeUsers(forAccountID accountID: String) async -> [PlexHomeUser] { [] }

    public func setPlexHomeUserForActiveProfile(accountID: String, user: PlexHomeUser?) {}

    public func submitPlexPIN(_ pin: String) {}
    public func cancelPlexPIN() { pendingPlexPINRequest = nil; plexPINError = nil }
    public func dismissPlexPINIfPresented() { pendingPlexPINRequest = nil }
    public func activeAccountsDidChange() {}
    public func ensurePlexIdentityForActiveProfile() { onIdentityChanged() }
    public func retryPlexPINRequirement() {}
    public func beginPlexReauthentication() {}
    public func cancelPlexReauthentication() {}

    public func waitForPlexPINRequirementCheck() async {}

    public func prefillPlexPIN(_ pin: String, forProfile profileID: String) {}

    public func validatePlexPIN(
        _ pin: String,
        forProfile profileID: String
    ) async -> PlexPINValidationResult {
        .unavailable
    }

    public func discoverToken(for accountID: String) -> String? { nil }

    public func resolveCloudToken(
        for account: Account, expectedRevision: CredentialRevision
    ) async throws -> String? {
        nil
    }

    public func resolveDiscoverToken(for accountID: String) async throws -> String? { nil }

    public func preserveLegacyOrigins(beforeRemoving ids: Set<String>) {}
    public func forgetAccount(_ id: String) {}
    public func resetAllForDebug() {
        pendingPlexPINRequest = nil
        pendingPlexUserSelection = nil
        plexDiscoverTokens.removeAll()
    }

    func presentUserSelection(_ selection: PendingPlexUserSelection?) {
        pendingPlexUserSelection = selection
    }

    public func clearUserSelection() {
        pendingPlexUserSelection = nil
    }
}