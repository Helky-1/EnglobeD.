import Foundation
import Observation
import TwitchKit

@MainActor
@Observable
public final class TwitchLinkSessionModel {
    public enum Phase: Equatable, Sendable {
        case notConfigured
        case disconnected
        case requestingCode
        case codeDisplayed
        case awaitingAuthorization
        case connected(displayName: String?)
        case expired
        case networkError(String)
    }

    public private(set) var phase: Phase = .disconnected
    public private(set) var userCode: String?
    public private(set) var verificationURI: String?
    public private(set) var expiresAt: Date?
    public private(set) var secondsRemaining: Int?

    private let client: any TwitchBrowsingClient
    private let onLinked: () -> Void
    @ObservationIgnored private var flow: Task<Void, Never>?
    @ObservationIgnored private var countdown: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()

    public init(
        client: any TwitchBrowsingClient = LiveTwitchBrowsingClient(),
        onLinked: @escaping () -> Void = {}
    ) {
        self.client = client
        self.onLinked = onLinked
    }

    public var keepsDisplayAwake: Bool {
        switch phase {
        case .requestingCode, .codeDisplayed, .awaitingAuthorization:
            return true
        default:
            return false
        }
    }

    public func bootstrap() async {
        await client.bootstrap()
        if await !client.isConfigured {
            phase = .notConfigured
            clearCode()
            return
        }
        if await client.isLinked {
            phase = .connected(displayName: await client.linkedDisplayName)
            clearCode()
        } else {
            phase = .disconnected
        }
    }

    public func start() {
        cancelFlow()
        let current = UUID()
        generation = current
        phase = .requestingCode
        clearCode()
        flow = Task { [weak self] in
            guard let self else { return }
            do {
                let code = try await self.client.beginDeviceCode()
                try Task.checkCancellation()
                guard self.generation == current else { return }
                self.userCode = code.userCode
                self.verificationURI = code.verificationURI
                self.expiresAt = Date().addingTimeInterval(code.expiresIn)
                self.phase = .codeDisplayed
                self.startCountdown(until: self.expiresAt!, generation: current)
                self.phase = .awaitingAuthorization
                let tokens = try await self.client.finishDeviceCode(code)
                try Task.checkCancellation()
                guard self.generation == current else { return }
                self.stopCountdown()
                self.clearCode()
                self.phase = .connected(displayName: tokens.displayName ?? tokens.login)
                self.onLinked()
            } catch is CancellationError {
                return
            } catch let error as TwitchError where error == .expired {
                guard self.generation == current else { return }
                self.stopCountdown()
                self.phase = .expired
            } catch let error as TwitchError where error == .cancelled {
                guard self.generation == current else { return }
                self.stopCountdown()
                self.phase = .disconnected
                self.clearCode()
            } catch let error as TwitchError where error == .notConfigured {
                guard self.generation == current else { return }
                self.stopCountdown()
                self.phase = .notConfigured
                self.clearCode()
            } catch {
                guard self.generation == current, !Task.isCancelled else { return }
                self.stopCountdown()
                let message = (error as? LocalizedError)?.errorDescription ?? "Network error"
                self.phase = .networkError(message)
            }
        }
    }

    public func refreshCode() {
        start()
    }

    public func cancel() {
        cancelFlow()
        clearCode()
        Task { [weak self] in
            guard let self else { return }
            if await self.client.isConfigured {
                self.phase = await self.client.isLinked
                    ? .connected(displayName: await self.client.linkedDisplayName)
                    : .disconnected
            } else {
                self.phase = .notConfigured
            }
        }
    }

    public func unlink() async throws {
        cancelFlow()
        clearCode()
        try await client.unlink()
        phase = .disconnected
    }

    private func cancelFlow() {
        generation = UUID()
        flow?.cancel()
        flow = nil
        stopCountdown()
    }

    private func clearCode() {
        userCode = nil
        verificationURI = nil
        expiresAt = nil
    }

    private func startCountdown(until expiresAt: Date, generation: UUID) {
        stopCountdown()
        countdown = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.generation == generation else { return }
                let remaining = max(0, Int(expiresAt.timeIntervalSinceNow.rounded(.down)))
                self.secondsRemaining = remaining
                if remaining <= 0 {
                    self.phase = .expired
                    self.flow?.cancel()
                    return
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func stopCountdown() {
        countdown?.cancel()
        countdown = nil
        secondsRemaining = nil
    }
}
