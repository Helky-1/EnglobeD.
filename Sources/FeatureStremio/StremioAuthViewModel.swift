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

    public typealias SignIn = @Sendable (String, String, String) async throws -> UserSession

    public var email = ""
    public var password = ""
    public private(set) var isSigningIn = false
    public private(set) var issue: LocalizedStringResource?

    private let deviceID: String
    private let onAuthenticated: (UserSession) throws -> Void
    private let signIn: SignIn
    private let reconnecting: UserSession?
    @ObservationIgnored private var flow: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()

    public init(
        deviceID: String,
        reconnecting: UserSession? = nil,
        signIn: @escaping SignIn = { email, password, deviceID in
            try await StremioProvider.signIn(email: email, password: password, deviceID: deviceID)
        },
        onAuthenticated: @escaping (UserSession) throws -> Void
    ) {
        self.deviceID = deviceID
        self.onAuthenticated = onAuthenticated
        self.signIn = signIn
        self.reconnecting = reconnecting
        if let reconnecting {
            email = reconnecting.userName
        }
    }

    public var canSignIn: Bool {
        !isSigningIn
            && !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !password.isEmpty
    }

    public func signInTapped() {
        guard canSignIn else { return }
        cancel()
        issue = nil
        let current = generation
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
    }

    private func show(_ error: any Error) {
        if error is CompletionError {
            issue = "Your Stremio account couldn't be saved. Please try again."
        } else if let error = error as? StremioError {
            issue = error.userFacingMessage
        } else if error as? AppError == .cancelled {
            return
        } else {
            issue = "Couldn't sign in to Stremio. Check your email and password, then try again."
        }
        PlozzLog.auth.error("Stremio sign-in could not be completed")
    }
}