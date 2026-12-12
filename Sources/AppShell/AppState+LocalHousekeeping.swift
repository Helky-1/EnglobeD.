import Foundation
import Observation
import AppRuntime
import CoreModels
import CoreUI
import CoreNetworking
import FeatureLiveTVCore
import FeatureWatchlistCore

// MARK: - Local state + stubs after cloud / music / downloads removal

extension AppState {
    static func writableStateDirectory() -> URL? {
        let fm = FileManager.default
        for domain in [FileManager.SearchPathDirectory.applicationSupportDirectory, .cachesDirectory] {
            if let url = try? fm.url(for: domain, in: .userDomainMask, appropriateFor: nil, create: true) {
                return url
            }
        }
        let tmp = fm.temporaryDirectory
        return (try? fm.createDirectory(at: tmp, withIntermediateDirectories: true)) != nil ? tmp : tmp
    }

    static func mediaAliasStorageDirectory() -> URL? {
        writableStateDirectory()?
            .appendingPathComponent("PlozzMediaState", isDirectory: true)
            .appendingPathComponent("AliasLedger", isDirectory: true)
    }

    static var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }

    public var offersRemoveEverywhere: Bool { false }

    public func scheduleCloudPublish() {}

    public func syncCloudNow() {}

    public func resetCloudSync() {}

    public func redownloadCloudSync() {}

    public func eraseCloudSyncData() {}

    public func completeICloudOnboarding(_ enabled: Bool) {
        _ = enabled
        SyncSetupFeatureFlag().isEnabled = false
    }

    public func restoreInitialICloudSetup() {
        initialSetupRestoration.cancel()
    }

    public func setUpManuallyAfterICloudRestore() {
        initialSetupRestoration.setUpManually(pause: {}, onReady: { [weak self] in
            self?.continueManualICloudSetupIfReady()
        })
    }

    public func continueManualICloudSetupIfReady() {
        guard isActiveProfileAuthorized, !profilesModel.activeProfile.needsSetup,
              initialSetupRestoration.isManualSetupPending,
              initialSetupRestoration.phase == .hidden else { return }
        guard initialSetupRestoration.resumeAfterManualSetup(for: profilesModel.activeProfileID) else {
            profileFlow.resumeSetupIfNeeded(manualICloudSetup: true)
            return
        }
        startCloudSyncIfEnabled()
    }

    public func setSyncSetupEnabled(_ on: Bool) {
        _ = on
        SyncSetupFeatureFlag().isEnabled = false
    }

    public func refreshPendingSyncedServers() {
        providerCredentialSync.reconcile()
    }

    public func ignorePendingSyncedServer(_ id: String) {
        var store = PendingSyncedServersStore()
        store.ignore(id)
        _ = id
    }

    public func clearPendingServerPrompt() {}

    public func removeAccountEverywhere(id: String) {
        var removed = RemovedAccountsStore()
        removed.markRemoved(id, at: Int(Date().timeIntervalSince1970))
        var pending = PendingSyncedServersStore()
        pending.removeSynced(id)
        removeAccount(id: id)
        refreshPendingSyncedServers()
    }

    public func clearRemovalTombstone(for id: String) {
        var removed = RemovedAccountsStore()
        guard removed.isRemoved(id) else { return }
        removed.clear(id)
        _ = id
    }

    func startCloudSyncIfEnabled() {
        guard !Self.isRunningUnitTests else { return }
        initialSetupRestoration.cancel()
        prepareMediaAliasLedger()
        observeLiveTVPortableSync()
    }

    func prepareMediaAliasLedger() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await self.mediaAliasLedger.loadProfiles(
                    self.profilesModel.profiles.map(\.id)
                )
                try await self.mediaAliasLedger.activate(
                    profileID: self.profilesModel.activeProfileID
                )
                await self.prepareUniversalWatchlist()
            } catch {
                PlozzLog.sync.error(
                    "Media aliases: local ledger preparation failed: \(error.localizedDescription)"
                )
            }
            self.armMediaAliasObservation()
            self.armMediaStateSnapshotObservation()
        }
    }

    func armMediaAliasObservation() {
        withObservationTracking {
            _ = profilesModel.profiles
            _ = profilesModel.activeProfileID
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                do {
                    try await self.mediaAliasLedger.loadProfiles(
                        self.profilesModel.profiles.map(\.id)
                    )
                    try await self.mediaAliasLedger.activate(
                        profileID: self.profilesModel.activeProfileID
                    )
                    await self.prepareUniversalWatchlist()
                } catch {
                    PlozzLog.sync.error(
                        "Media aliases: profile activation failed: \(error.localizedDescription)"
                    )
                }
                self.armMediaAliasObservation()
            }
        }
    }

    func armMediaStateSnapshotObservation() {
        withObservationTracking {
            _ = mediaAliasLedger.snapshotsByProfile
            _ = universalWatchlist.snapshotsByProfile
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.armMediaStateSnapshotObservation()
            }
        }
    }

    func captureMediaStateSyncRecords(
        fallback: [SyncRecordID: Data]
    ) async -> [SyncRecordID: Data] {
        var captured = fallback
        do {
            captured = try await mediaAliasLedger.captureAllAliasSyncRecords(
                profileIDs: profilesModel.profilesForSync.map(\.id),
                fallback: fallback
            )
            for profile in profilesModel.profilesForSync {
                try universalWatchlist.hydrate(profileID: profile.id)
                captured.merge(
                    try universalWatchlist.captureSyncRecords(
                        profileID: profile.id,
                        fallback: fallback
                    ),
                    uniquingKeysWith: { _, watchlist in watchlist }
                )
            }
        } catch {
            PlozzLog.sync.error(
                "Media aliases: capture failed; preserving sync baseline: \(error.localizedDescription)"
            )
            captured = fallback
        }
        let pending = profilesModel.pendingSyncedDeletionProfileIDs
        return captured.filter { name, _ in
            let profileID = MediaStateRecordKey.parse(name)?.profileID
                ?? WatchlistMediaStateRecordKey.parse(name)?.profileID
            return profileID.map { !pending.contains($0) } ?? true
        }
    }

    func applyMediaStateSyncRecords(
        _ changes: SyncLocalChanges, localCaptureDigests: [SyncRecordID: Data]? = nil
    ) async {
        var parsed: [MediaAliasRemoteChange] = []
        var watchlistChanges: [String: [WatchlistMediaStateRecordKey: Data]] = [:]
        var invalidNameCount = 0
        for (recordName, value) in changes {
            if let key = MediaStateRecordKey.parse(recordName) {
                parsed.append(MediaAliasRemoteChange(key: key, value: value))
            } else if let key = WatchlistMediaStateRecordKey.parse(recordName) {
                if let value {
                    watchlistChanges[key.profileID, default: [:]][key] = value
                }
            } else {
                invalidNameCount += 1
            }
        }
        if invalidNameCount > 0 {
            PlozzLog.sync.error(
                "Media aliases: rejected \(invalidNameCount) invalid record name(s)"
            )
        }
        do {
            let report = try await mediaAliasLedger.applyRemoteChanges(parsed)
            if !report.rejectedRecordNames.isEmpty {
                PlozzLog.sync.error(
                    "Media aliases: rejected \(report.rejectedRecordNames.count) malformed record(s)"
                )
            }
        } catch {
            PlozzLog.sync.error("Media aliases: remote apply failed")
        }

        var appliedWatchlistCount = 0
        var rejectedWatchlistCount = 0
        var ignoredDeletedProfileCount = 0
        for profileID in watchlistChanges.keys.sorted() {
            guard let records = watchlistChanges[profileID] else { continue }
            do {
                let report = try universalWatchlist.applyRemoteSyncRecords(
                    profileID: profileID,
                    changes: records,
                    localCaptureDigests: localCaptureDigests
                )
                appliedWatchlistCount += report.appliedCount
                rejectedWatchlistCount += report.rejectedCount
                ignoredDeletedProfileCount += report.ignoredDeletedProfileRecordNames.count
                if report.appliedCount > 0 {
                    try universalWatchlist.reconcileAliases(
                        profileID: profileID,
                        aliasSnapshot: mediaAliasLedger.snapshotsByProfile[profileID] ?? .empty
                    )
                }
            } catch {
                rejectedWatchlistCount += records.count
            }
        }
        if rejectedWatchlistCount > 0 || ignoredDeletedProfileCount > 0 {
            PlozzLog.sync.error(
                "Watchlist sync rejected=\(rejectedWatchlistCount) ignoredDeletedProfile=\(ignoredDeletedProfileCount)"
            )
        }
        if appliedWatchlistCount > 0 {
            announceUniversalWatchlistDidChange()
        }
    }

    func removeMediaAliases(forProfileID profileID: String) {
        removeLiveTVPortableProfile(profileID)
        removeUniversalWatchlist(forProfileID: profileID)
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                try await self.mediaAliasLedger.removeProfile(profileID)
            } catch {
                PlozzLog.sync.error(
                    "Media aliases: profile removal failed: \(error.localizedDescription)"
                )
            }
        }
    }
}