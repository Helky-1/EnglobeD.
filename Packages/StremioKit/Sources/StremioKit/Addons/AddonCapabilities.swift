import Foundation

/// Capability helpers derived from an addon manifest.
public enum AddonCapabilities: Sendable {
    /// Whether the addon advertises support for a resource/type/idPrefix combo.
    /// Resource object overrides take priority over manifest-level types/idPrefixes.
    /// A missing `idPrefixes` accepts all ids.
    public static func supports(
        manifest: AddonManifest,
        resource: String,
        type: String,
        idPrefix: String
    ) -> Bool {
        guard let entry = manifest.resources.first(where: { $0.resourceName == resource }) else {
            return false
        }
        let types = entry.overrideTypes ?? manifest.types
        if !types.isEmpty {
            guard types.contains(type) else { return false }
        }

        let prefixes = entry.overrideIdPrefixes ?? manifest.idPrefixes
        guard let prefixes else {
            return true
        }
        if prefixes.isEmpty { return true }
        return prefixes.contains { idPrefix.hasPrefix($0) || $0 == idPrefix }
    }

    /// Catalogs listable on Home (no blocking required extras).
    public static func catalogs(forHome manifest: AddonManifest) -> [CatalogDefinition] {
        manifest.catalogs.filter { !$0.requiresExtra }
    }

    /// Catalogs that advertise a `search` extra.
    public static func searchCatalogs(manifest: AddonManifest) -> [CatalogDefinition] {
        manifest.catalogs.filter(\.supportsSearch)
    }
}
