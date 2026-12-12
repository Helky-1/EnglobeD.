import CoreModels
import CoreNetworking
import Foundation
import Observation
import ProviderStremio
import StremioKit

@MainActor
@Observable
public final class StremioAuthViewModel {
    public enum CompletionError: Error { case persistence }

    public enum Mode: String, Hashable, CaseIterable, Sendable {
        case qr
        case account
    }

    public typealias SignIn = @Sendable (String, String, String) async throws -> UserSession
    public typealias CreateLink = @Sendable () async throws -> StremioLinkChallenge
    public typealias PollLink = @Sendable (String) async throws -> StremioLinkAuthKey?
    public typealias CompleteLink = @Sendable (String, String) async throws -> (
        session: UserSession, addons: [AddonDescriptor]
    )

    public var mode: Mode = .qr
    public var email = ""
    public var password = ""
    public private(set) var isSigningIn = false
    public private(set) var isCreatingLink = false
    public private(set) var isWaitingForLink = false
    public private(set) var isRecoveringAddons = false
    public private(set) var challenge: StremioLinkChallenge?
    public private(set) var linkExpiresAt: Date?
    public private(set) var recoveredAddonCount: Int?
    public private(set) var issue: LocalizedStringResource?

    public static let defaultLinkLifetime: TimeInterval = 5 * 60
    public static let defaultPollIntervalNanoseconds: UInt64 = 2_000_000_000

    private let deviceID: String
    private let onAuthenticated: (UserSession) throws -> Void
    private let signIn: SignIn
    private let createLink: CreateLink
    private let pollLink: PollLink
    private let completeLink: CompleteLink
    private let reconnecting: UserSession?
    private let linkLifetime: TimeInterval
    private let pollIntervalNanoseconds: UInt64
    @ObservationIgnored private var flow: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()

    public init(
        deviceID: String,
        reconnecting: UserSession? = nil,
        linkLifetime: TimeInterval = StremioAuthViewModel.defaultLinkLifetime,
        pollIntervalNanoseconds: UInt64 = StremioAuthViewModel.defaultPollIntervalNanoseconds,
        signIn: @escaping SignIn = { email, password, deviceID in
            try await StremioProvider.signIn(email: email, password: password, deviceID: deviceID)
        },
        createLink: @escaping CreateLink = {
            try await StremioProvider.createLinkChallenge()
        },
        pollLink: @escaping PollLink = { code in
            try await StremioProvider.pollLinkChallenge(code: code)
        },
        completeLink: @escaping CompleteLink = { authKey, deviceID in
            try await StremioProvider.completeLinkSignIn(authKey: authKey, deviceID: deviceID)
        },
        onAuthenticated: @escaping (UserSession) throws -> Void
    ) {
        self.deviceID = deviceID
        self.onAuthenticated = onAuthenticated
        self.signIn = signIn
        self.createLink = createLink
        self.pollLink = pollLink
        self.completeLink = completeLink
        self.reconnecting = reconnecting
        self.linkLifetime = linkLifetime
        self.pollIntervalNanoseconds = pollIntervalNanoseconds
        if let reconnecting {
            email = reconnecting.userName
            mode = .account
        }
    }

    public var canSignIn: Bool {
        !isBusy
            && !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !password.isEmpty
    }

    public var isBusy: Bool {
        isSigningIn || isCreatingLink || isWaitingForLink || isRecoveringAddons
    }

    public var keepsDisplayAwake: Bool {
        isSigningIn || isCreatingLink || isWaitingForLink || isRecoveringAddons
    }

    public func selectMode(_ mode: Mode) {
        guard self.mode != mode else { return }
        cancelLinkFlow(keepingIssue: false)
        self.mode = mode
        issue = nil
        recoveredAddonCount = nil
        if mode == .qr {
            startLink()
        }
    }

    public func startLink() {
        cancelLinkFlow(keepingIssue: false)
        issue = nil
        recoveredAddonCount = nil
        let current = UUID()
        generation = current
        isCreatingLink = true
        flow = Task { [weak self] in
            guard let self else { return }
            do {
                let challenge = try await self.createLink()
                try Task.checkCancellation()
                guard self.generation == current else { return }
                self.challenge = challenge
                self.linkExpiresAt = Date().addingTimeInterval(self.linkLifetime)
                self.isCreatingLink = false
                self.isWaitingForLink = true
                await self.poll(challenge: challenge, generation: current)
            } catch {
                guard self.generation == current, !Task.isCancelled else { return }
                self.isCreatingLink = false
                self.isWaitingForLink = false
                self.show(error)
            }
        }
    }

    public func refreshLink() {
        startLink()
    }

    public func signInTapped() {
        guard canSignIn else { return }
        cancelLinkFlow(keepingIssue: false)
        issue = nil
        recoveredAddonCount = nil
        let current = UUID()
        generation = current
        isSigningIn = true
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        flow = Task { [weak self, deviceID, signIn] in
            do {
                var session = try await signIn(trimmedEmail, password, deviceID)
                try Task.checkCancellation()
                guard let self, self.generation == current else { return }
                if let previous = self.reconnecting {
                    session.server.id = previous.server.id
                    session.userID = previous.userID
                }
                self.isSigningIn = false
                try self.onAuthenticated(session)
            } catch {
                guard let self, self.generation == current, !Task.isCancelled else { return }
                self.isSigningIn = false
                self.show(error)
            }
        }
    }

    public func cancel() {
        generation = UUID()
        flow?.cancel()
        flow = nil
        isSigningIn = false
        isCreatingLink = false
        isWaitingForLink = false
        isRecoveringAddons = false
        challenge = nil
        linkExpiresAt = nil
    }

    private func cancelLinkFlow(keepingIssue: Bool) {
        generation = UUID()
        flow?.cancel()
        flow = nil
        isSigningIn = false
        isCreatingLink = false
        isWaitingForLink = false
        isRecoveringAddons = false
        challenge = nil
        linkExpiresAt = nil
        if !keepingIssue { issue = nil }
    }

    private func poll(challenge: StremioLinkChallenge, generation: UUID) async {
        while !Task.isCancelled, self.generation == generation {
            if let expiresAt = linkExpiresAt, Date() >= expiresAt {
                isWaitingForLink = false
                self.challenge = nil
                issue = StremioError.linkExpired.userFacingMessage
                return
            }
            do {
                if let auth = try await pollLink(challenge.code) {
                    try Task.checkCancellation()
                    guard self.generation == generation else { return }
                    isWaitingForLink = false
                    isRecoveringAddons = true
                    var completed = try await completeLink(auth.authKey, deviceID)
                    try Task.checkCancellation()
                    guard self.generation == generation else { return }
                    if let previous = reconnecting {
                        completed.session.server.id = previous.server.id
                        completed.session.userID = previous.userID
                    }
                    recoveredAddonCount = completed.addons.count
                    isRecoveringAddons = false
                    try onAuthenticated(completed.session)
                    return
                }
            } catch {
                guard self.generation == generation, !Task.isCancelled else { return }
                isWaitingForLink = false
                isRecoveringAddons = false
                show(error)
                return
            }
            try? await Task.sleep(nanoseconds: pollIntervalNanoseconds)
        }
    }

    private func show(_ error: any Error) {
        if error is CompletionError {
            issue = "Your Stremio account couldn't be saved. Please try again."
            return
        }
        if let error = error as? StremioError {
            if error == .linkPending || error == .cancelled { return }
            issue = error.userFacingMessage
            PlozzLog.auth.error("Stremio sign-in could not be completed")
            return
        }
        if error as? AppError == .cancelled { return }
        issue = mode == .qr
            ? "Couldn't finish Stremio QR sign-in. Generate a new code and try again."
            : "Couldn't sign in to Stremio. Check your email and password, then try again."
        PlozzLog.auth.error("Stremio sign-in could not be completed")
    }
}
