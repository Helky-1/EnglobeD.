import Foundation

/// Extra parameter declared on a catalog (search, skip, genre, …).
public struct ExtraDefinition: Codable, Sendable, Equatable, Hashable {
    public var name: String
    public var isRequired: Bool
    public var options: [String]
    public var optionsLimit: Int?

    public init(
        name: String,
        isRequired: Bool = false,
        options: [String] = [],
        optionsLimit: Int? = nil
    ) {
        self.name = name
        self.isRequired = isRequired
        self.options = options
        self.optionsLimit = optionsLimit
    }

    private enum CodingKeys: String, CodingKey {
        case name, isRequired, options, optionsLimit
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        isRequired = try container.decodeIfPresent(Bool.self, forKey: .isRequired) ?? false
        options = try container.decodeIfPresent([String].self, forKey: .options) ?? []
        optionsLimit = container.decodeFlexibleInt(forKey: .optionsLimit)
    }

    public var required: Bool { isRequired }
}

/// Catalog entry from an addon manifest.
public struct CatalogDefinition: Codable, Sendable, Equatable, Hashable {
    public var type: String
    public var id: String
    public var name: String?
    public var extra: [ExtraDefinition]

    public init(
        type: String,
        id: String,
        name: String? = nil,
        extra: [ExtraDefinition] = []
    ) {
        self.type = type
        self.id = id
        self.name = name
        self.extra = extra
    }

    private enum CodingKeys: String, CodingKey {
        case type, id, name, extra, extraSupported, extraRequired
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(String.self, forKey: .type)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        if container.contains(.extra), !(try container.decodeNil(forKey: .extra)) {
            extra = try container.decodeLossyElements(ExtraDefinition.self, forKey: .extra)
        } else {
            let supported = try container.decodeIfPresent([String].self, forKey: .extraSupported) ?? []
            let required = Set(try container.decodeIfPresent([String].self, forKey: .extraRequired) ?? [])
            extra = supported.map { ExtraDefinition(name: $0, isRequired: required.contains($0)) }
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encode(extra, forKey: .extra)
    }

    public var supportsSearch: Bool {
        extra.contains { $0.name == "search" }
    }

    public var supportsSkip: Bool {
        extra.contains { $0.name == "skip" }
    }

    public var supportsGenre: Bool {
        extra.contains { $0.name == "genre" }
    }

    /// True when a required extra other than `search`/`skip` blocks Home listing.
    /// A catalog whose only required extra is `search` remains usable for search.
    public var requiresExtra: Bool {
        let blocking = extra.filter { entry in
            entry.isRequired && entry.name != "search" && entry.name != "skip"
        }
        return !blocking.isEmpty
    }
}
