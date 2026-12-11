import CryptoKit
import Foundation
import Observation
#if canImport(OSLog)
import OSLog
#endif

public struct TrackerHistorySyncIdentity: Codable, Equatable, Sendable {
    public let trackerID: String
    public let connectionID: String
    public let allowsForegroundChecks: Bool

    public init(trackerID: String, connectionID: String, allowsForegroundChecks: Bool = true) {
        self.trackerID = trackerID
        self.connectionID = connectionID
        self.allowsForegroundChecks = allowsForegroundChecks
    }
}

public enum TrackerHistorySyncCategory: String, Codable, CaseIterable, Sendable {
    case watched, resume

    func includes(_ fact: TrackerHistoryObservation.Fact) -> Bool {
        switch (self, fact) {
        case (.watched, .watched), (.watched, .explicitlyUnwatched), (.watched, .animeList),
             (.watched, .episodeCount), (.resume, .resume), (.resume, .resumePercentage), (.resume, .pausedPercentage),
             (.resume, .explicitlyClearedResume): true
        default: false
        }
    }
}

public enum TrackerHistorySyncError: Error, Equatable {
    case unavailable, permissionChanged, historyTooLarge, timedOut, revocationFailed
}

public struct TrackerHistorySyncResult: Codable, Equatable, Sendable {
    public enum Outcome: String, CaseIterable, Codable, Sendable {
        case updated, alreadyMatched, noMatch, multipleMatches, libraryConflict, trackerConflict
        case unsupported, incompatibleRuntime, wouldClearHistory, unconfirmed, previousUnconfirmed
        case playing, leftToCheck
    }

    /// Counts belong to this check and library, not the lifetime delivery ledger.
    /// Applied/compared rows can combine repeat watches; deferred counts are source entries.
    public struct Library: Codable, Equatable, Sendable {
        public let accountID: String
        public fileprivate(set) var counts: [Outcome: Int] = [:]
    }

    public let completedAt: Date
    public let confirmedCount: Int
    public let hasMoreChanges: Bool
    public var libraries: [Library]? = nil // Older results did not retain the breakdown.
}

public enum TrackerHistorySyncCheckStatus: String, Codable, Sendable {
    /// Started, but no finish was recorded (including cancellation or process exit).
    case incomplete
    case failed, completed
}

/// Counts describe one provider read, not overall import completion.
public enum TrackerHistoryReadDetail: Equatable, Sendable {
    case watches(page: Int, total: Int), verifyingRange(page: Int, total: Int)
    case waiting(until: Date)
    @TaskLocal public static var report: (@MainActor @Sendable (Self?) -> Void)?
}

public struct TrackerHistorySyncGrant: DurableLocalStateValue, Equatable {
    public static let durableLocalStateSchemaID = "tracker-history-sync-grant.v1"
    static let currentBetaConsentVersion = 1
    public let id: UUID
    public let identity: TrackerHistorySyncIdentity
    public let scope: WatchMutationServerScope
    public let categories: Set<TrackerHistorySyncCategory>
    public let createdAt: Date
    public var enabled: Bool
    public var lastAttemptAt: Date?
    public var reviewCount: Int
    // Shares added together share an observation baseline, not delivery receipts
    // or continuation proof. A re-added account starts a new enrollment.
    var enrollmentIDs: [String: UUID]?
    // An absent version is a pre-beta grant, not consent to this beta.
    var betaConsentVersion: Int?
    // Applies only to original shares with uninterrupted watched consent.
    var includesExistingWatched: Bool?
    // A historical watched-only confirmation is not permission to backfill progress.
    var includesExistingResumes: Bool?
    var checkID: UUID?
    public internal(set) var lastCheckStatus: TrackerHistorySyncCheckStatus?
    /// The last successful check of this selection, not necessarily the latest attempt.
    public internal(set) var lastCompletedResult: TrackerHistorySyncResult?

    var authorizesSync: Bool { enabled && betaConsentVersion == Self.currentBetaConsentVersion }
}
