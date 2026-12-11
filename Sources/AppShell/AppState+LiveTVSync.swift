#if canImport(SwiftUI)
import AppRuntime
import CoreModels
import CoreNetworking
import CoreUI
import FeatureLiveTV
import Foundation
import Observation
import SwiftUI

extension AppState {
    static func makeLiveTVPortableSync(profiles: ProfilesModel) -> LiveTVPortableSyncBridge? {
        guard let directory = LiveTVPortableSyncBridge.storageDirectory() else { return nil }
        return LiveTVPortableSyncBridge.makeRuntime(profiles: profiles, directory: directory)
    }

    func observeLiveTVPortableSync() {
        guard liveTVPortableSyncLifecycle == nil, let bridge = liveTVPortableSync else { return }
        liveTVPortableSyncLifecycle = LiveTVPortableSyncLifecycle(
            profiles: profilesModel, observesLibraryRuntime: true
        ) { [weak self] in
            self?.liveTVPortableSync?.refreshParticipation()
        }
        LiveTVPortableSyncPresentation.shared.connect(
            profiles: profilesModel, isAvailable: { [weak bridge] in bridge != nil },
            pendingSources: { [weak bridge] profiles in
                guard let bridge, let store = bridge.sourceSetupStore(profileID: profiles.activeProfileID) else {
                    return AnyView(EmptyView())
                }
                return AnyView(LiveTVPortablePendingSources(
                    directory: bridge.stateDirectory, sourceStore: store
                ))
            }
        ) { [weak bridge] in
            bridge?.statusSummary(profileID: $0)
        }
    }

    func removeLiveTVPortableProfile(_ profileID: String) {
        do { try liveTVPortableSync?.removeProfile(profileID) }
        catch { PlozzLog.sync.error("Live TV sync: profile removal could not be recorded") }
    }

    func resetLiveTVPortableSync() {
        if let bridge = liveTVPortableSync { bridge.accountDidChange() }
        else { LiveTVPortableSyncPreferenceStore.accountDidChange() }
    }
}
#endif