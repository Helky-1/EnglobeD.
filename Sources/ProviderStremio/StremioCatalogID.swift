import Foundation

/// Stable library identity for one Stremio addon catalog.
public struct StremioCatalogID: Hashable, Sendable {
    public var transportURL: String
    public var type: String
    public var catalogID: String

    public init(transportURL: String, type: String, catalogID: String) {
        self.transportURL = transportURL
        self.type = type
        self.catalogID = catalogID
    }

    private static let separator = "\u{1f}"

    public var rawValue: String {
        [transportURL, type, catalogID].joined(separator: Self.separator)
    }

    public init?(rawValue: String) {
        let parts = rawValue.split(separator: Character(Self.separator), omittingEmptySubsequences: false)
            .map(String.init)
        guard parts.count == 3,
              !parts[0].isEmpty, !parts[1].isEmpty, !parts[2].isEmpty else { return nil }
        self.init(transportURL: parts[0], type: parts[1], catalogID: parts[2])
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
