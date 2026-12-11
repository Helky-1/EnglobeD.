import CoreModels
import CoreNetworking
import CoreUI
import Foundation

@MainActor
final class ServerPhotoRefresh {
    private var started = false

    init() {}

    @discardableResult
    func schedule(hub: AccountsProvidersModel, profiles: ProfilesModel, foreground: Bool) -> [Task<Void, Never>] {
        if foreground { started = true }
        guard started else { return [] }
        let online = hub.localProviders == nil && !OfflineMode.shared.isEnabled
        guard online else { return [] }
        let eligible = hub.accounts.filter {
            hub.activeAccountIDs.contains($0.id) && $0.server.provider == .iptv
        }
        return eligible.compactMap { account in
            Task(priority: .utility) { [weak hub] in
                guard let hub, let provider = hub.provider(forAccountID: account.id) as? any ServerProfilePhotoProviding else {
                    return
                }
                _ = try? await provider.currentProfilePhoto()
            }
        }
    }

    static func savedPlexPhotos(account: Account, profiles: [Profile]) -> [ProfilePhotoSource: URL] {
        [:]
    }
}