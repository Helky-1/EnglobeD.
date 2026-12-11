#if canImport(SwiftUI)
import CoreModels
import RatingsService


/// Bundle of user-scoped sync + external-ratings services threaded into the tab
/// hierarchy. Grouped so `MainTabView` and its tabs take one value instead of many
/// separate service arguments.
struct SyncServices {
    let ratingsProvider: any ExternalRatingsProviding
}
#endif