import Foundation

/// Content facts, not visibility preferences. In particular an IPTV login alone
/// says nothing about whether its catalogue contains movies or shows.
public struct NavigationContentAvailability: Equatable, Sendable {
    public let hasHomeContent: Bool
    public let hasSearchContent: Bool
    public let hasWatchlistItems: Bool
    public let hasUpcomingContent: Bool
    public let prefersLiveTV: Bool
    private let hasMusicOnlyAccount: Bool

    public init(
        accounts: [Account],
        libraries: [AggregatedLibrary],
        discoveredAccountIDs: Set<String>,
        disabledLibraryKeys: Set<String>,
        hasDiscoverySearch: Bool,
        hasWatchlistItems: Bool,
        hasWatchlistTitles: Bool = false
    ) {
        _ = discoveredAccountIDs
        let accountIDs = Set(accounts.map(\.id))
        hasMusicOnlyAccount = false
        let hasLibraries = libraries.contains {
            accountIDs.contains($0.accountID)
                && !disabledLibraryKeys.contains($0.key)
                && !$0.library.isMusic
        }
        let hasUnresolvedMediaServer = false
        hasSearchContent = hasLibraries || hasDiscoverySearch
        hasHomeContent = hasSearchContent || !accounts.isEmpty
        self.hasWatchlistItems = hasWatchlistItems
        let hasReleaseLibrary = libraries.contains {
            accountIDs.contains($0.accountID)
                && !disabledLibraryKeys.contains($0.key)
                && $0.library.supportsUpcomingReleases
        }
        hasUpcomingContent = hasReleaseLibrary || hasWatchlistTitles || hasDiscoverySearch
        prefersLiveTV = (!hasHomeContent && !hasMusicOnlyAccount)
            || (!accounts.isEmpty && accounts.allSatisfy { $0.server.provider == .iptv } && !hasLibraries)
    }

    public var automaticallyHiddenKeys: Set<String> {
        var hidden: Set<String> = []
        // Home stays visible even when empty so the "Connect Stremio" empty state
        // remains reachable. Search is a first-class Englobed tab (phase 5).
        if !hasWatchlistItems { hidden.insert(NavigationLibraryLayout.watchlistKey) }
        if !hasUpcomingContent { hidden.insert(NavigationLibraryLayout.upcomingKey) }
        // Destinations outside Englobed's five-tab shell.
        hidden.formUnion([
            NavigationLibraryLayout.watchlistKey,
            NavigationLibraryLayout.upcomingKey,
            NavigationLibraryLayout.musicKey,
            NavigationLibraryLayout.downloadsKey,
            NavigationLibraryLayout.discoverKey,
        ])
        return hidden
    }

    public var prefersMusic: Bool { false }

    /// Only a successful answer can remove an account's remembered libraries.
    public static func reconcileLibraries(
        discovered: [AggregatedLibrary],
        unreachableAccountIDs: Set<String>,
        remembered: [AggregatedLibrary]
    ) -> [AggregatedLibrary] {
        let carriedOver = remembered.filter { unreachableAccountIDs.contains($0.accountID) }
        var seen: Set<String> = []
        return (discovered + carriedOver).filter { seen.insert($0.key).inserted }
    }
}