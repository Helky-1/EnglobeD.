import Foundation

/// Stable library identity for one Stremio addon catalog.
///
/// Format: `{transportURL}|{type}|{catalogID}` (see design note). Also accepts
/// the legacy unit-separator form written by earlier Englobed builds.
public struct StremioCatalogID: Hashable, Sendable {
    public var transportURL: String
    public var type: String
    public var catalogID: String

    public init(transportURL: String, type: String, catalogID: String) {
        self.transportURL = transportURL
        self.type = type
        self.catalogID = catalogID
    }

    private static let separator = "|"
    private static let legacySeparator = "\u{1f}"

    public var rawValue: String {
        [transportURL, type, catalogID].joined(separator: Self.separator)
    }

    public init?(rawValue: String) {
        if let parsed = Self.parse(rawValue, separator: Self.separator)
            ?? Self.parse(rawValue, separator: Self.legacySeparator)
        {
            self = parsed
        } else {
            return nil
        }
    }

    private static func parse(_ rawValue: String, separator: String) -> StremioCatalogID? {
        let parts = rawValue.split(separator: Character(separator), omittingEmptySubsequences: false)
            .map(String.init)
        guard parts.count == 3,
              !parts[0].isEmpty, !parts[1].isEmpty, !parts[2].isEmpty else { return nil }
        return StremioCatalogID(transportURL: parts[0], type: parts[1], catalogID: parts[2])
    }
}

enum StremioSeasonID {
    static func make(seriesID: String, season: Int) -> String {
        "\(seriesID)#season=\(season)"
    }

    static func parse(_ value: String) -> (seriesID: String, season: Int)? {
        guard let range = value.range(of: "#season=") else { return nil }
        let seriesID = String(value[..<range.lowerBound])
        guard let season = Int(value[range.upperBound...]), !seriesID.isEmpty else { return nil }
        return (seriesID, season)
    }
}
