import CoreModels
import Foundation

@MainActor
protocol ExternalPlaybackExecutionLease: AnyObject {
    var isValid: Bool { get }
    func onExpiration(_ handler: @escaping @MainActor () -> Void)
    func update(deliveredBytes: Int64)
    func finish(success: Bool)
}

@MainActor
enum ExternalPlaybackExecution {
    static var isSupported: Bool {
        return false
    }

    static func acquire(title: String, player: ExternalPlayer, bytes: Int64) async throws -> any ExternalPlaybackExecutionLease {
        throw ExternalPlayerError.unsupportedSource
    }
}

/// Admission is not submission: never leave Plozz until the OS actually starts
/// the work. Late grants after timeout/cancellation are completed immediately.
@MainActor
final class ExternalPlaybackAdmission {
    private var result: Result<any ExternalPlaybackExecutionLease, Error>?
    private var continuation: CheckedContinuation<any ExternalPlaybackExecutionLease, Error>?

    func receiver() -> @MainActor (Result<any ExternalPlaybackExecutionLease, Error>) -> Void {
        { [weak self] result in
            if let self { self.resolve(result) }
            else if case .success(let lease) = result { lease.finish(success: false) }
        }
    }

    func resolve(_ result: Result<any ExternalPlaybackExecutionLease, Error>) {
        guard self.result == nil else {
            if case .success(let lease) = result { lease.finish(success: false) }
            return
        }
        self.result = result
        continuation?.resume(with: result)
        continuation = nil
    }

    func cancel() {
        if case .success(let lease) = result { lease.finish(success: false) }
        resolve(.failure(CancellationError()))
    }

    func wait() async throws -> any ExternalPlaybackExecutionLease {
        if let result { return try result.get() }
        return try await withCheckedThrowingContinuation { continuation = $0 }
    }
}
