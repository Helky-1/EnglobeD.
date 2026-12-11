import Foundation
import Observation
import CoreModels
import CoreNetworking

@MainActor
@Observable
public final class ServerAddressesModel {
    public private(set) var account: Account
    public var address = ""
    public private(set) var isWorking = false
    public private(set) var errorMessage: LocalizedStringResource?
    public private(set) var pairingServer: MediaServer?
    private let store: any AccountPersisting
    private let http: any HTTPClient
    private let isAuthorized: @MainActor () -> Bool
    private let onChanged: @MainActor () -> Void
    private var generation = UUID()

    public init(
        account: Account, store: any AccountPersisting,
        http: any HTTPClient = URLSessionHTTPClient(session: .plozzDiscovery),
        isAuthorized: @escaping @MainActor () -> Bool,
        onChanged: @escaping @MainActor () -> Void
    ) {
        self.account = account
        self.store = store
        self.http = http
        self.isAuthorized = isAuthorized
        self.onChanged = onChanged
    }

    public var alternatives: [URL] { account.server.alternateConnectionURLs ?? [] }

    public func add() async {
        guard !isWorking else { return }
        errorMessage = "Alternate addresses are not supported for this source."
        _ = http
    }

    public func completePairing(_ session: UserSession) async {
        pairingServer = nil
        errorMessage = "Alternate addresses are not supported for this source."
        _ = session
    }

    public func remove(_ url: URL) {
        guard !isWorking else { return }
        do {
            try requireCurrent(generation)
            try save(alternatives.filter { $0 != url })
            errorMessage = nil
        } catch { show(error, generation: generation) }
    }

    public func cancelPairing() { pairingServer = nil }

    public func cancel() {
        generation = UUID()
        pairingServer = nil
        isWorking = false
    }

    private func save(_ alternatives: [URL]) throws {
        try store.updateServerAddresses(expected: account, alternatives: alternatives)
        account.server.alternateConnectionURLs = alternatives.isEmpty ? nil : alternatives
        onChanged()
    }

    private func requireCurrent(_ current: UUID) throws {
        try Task.checkCancellation()
        guard current == generation, isAuthorized() else { throw AppError.cancelled }
    }

    private func show(_ error: Error, generation current: UUID) {
        guard generation == current, !Task.isCancelled,
              !(error is CancellationError), error as? AppError != .cancelled else { return }
        if let error = error as? AppError {
            errorMessage = error.userMessage
        } else {
            errorMessage = "The address could not be saved. Try again."
        }
    }

    public static func normalizedAddress(_ raw: String, provider: ProviderKind) throws -> URL {
        let port = provider == .iptv ? 80 : 8096
        guard let url = ServerURLNormalizer.normalize(raw, defaultPort: port),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil,
              url.port.map({ (1...65535).contains($0) }) ?? true,
              !url.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
        else { throw AppError.invalidResponse }
        return url
    }
}