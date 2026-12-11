#if canImport(SwiftUI)
import CoreModels
import RatingsService
import SeerService
import PublicMetaDBService

/// Bundle of user-scoped sync + external-ratings services threaded into the tab
/// hierarchy. Grouped so `MainTabView` and its tabs take one value instead of many
/// separate service arguments.
struct SyncServices {
    let ratingsProvider: any ExternalRatingsProviding
    var publicMetaDB: PublicMetaDBService? = nil
    var makePublicMetaDBHistoryImport: (@MainActor () -> TrackerHistoryImportSession)? = nil
    let seer: SeerService
}
#endif