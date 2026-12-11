import CoreModels
import Foundation

/// Bridges Stremio IMDb ids into the existing MetadataKit / TMDB enrichment path.
///
/// Englobed must not create a second TMDB client. When `MediaItem.providerIDs`
/// already carries an IMDb id (`tt…`), detail/hero enrichment pipelines pick it
/// up asynchronously after the first paint (`catalogIdentityRequiresEnrichment`).
public enum StremioMetadataEnrichment {
    /// Returns the IMDb id suitable for MetadataKit when the Stremio item id is IMDb-shaped.
    public static func imdbID(for item: MediaItem) -> String? {
        if let existing = item.providerIDs[ProviderIDNamespace.imdb.canonicalKey] {
            return existing
        }
        return StremioMapping.imdbID(from: item.id)
            ?? item.seriesID.flatMap(StremioMapping.imdbID(from:))
    }

    /// Ensures IMDb provider IDs are present so enrichment can run without blocking UI.
    public static func seedingProviderIDs(on item: inout MediaItem) {
        guard let imdb = imdbID(for: item) else { return }
        if item.providerIDs[ProviderIDNamespace.imdb.canonicalKey] == nil {
            item.providerIDs[ProviderIDNamespace.imdb.canonicalKey] = imdb
        }
    }
}
