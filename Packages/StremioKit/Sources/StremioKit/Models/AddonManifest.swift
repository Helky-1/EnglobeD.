import Foundation

/// Manifest resource: either a short name string or a full object.
public enum ResourceDeclaration: Codable, Sendable, Equatable, Hashable {
    case name(String)
    case detailed(Detailed)

    public struct Detailed: Codable, Sendable, Equatable, Hashable {
        public var name: String
        public var types: [String]?
        public var idPrefixes: [String]?

        public init(name: String, types: [String]? = nil, idPrefixes: [String]? = nil) {
            self.name = name
            self.types = types
            self.idPrefixes = idPrefixes
        }
    }

    public var resourceName: String {
        switch self {
        case .name(let value): return value
        case .detailed(let value): return value.name
        }
    }

    public var overrideTypes: [String]? {
        switch self {
        case .name: return nil
        case .detailed(let value): return value.types
        }
    }

    public var overrideIdPrefixes: [String]? {
        switch self {
        case .name: return nil
        case .detailed(let value): return value.idPrefixes
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let name = try? container.decode(String.self) {
            self = .name(name)
            return
        }
        self = .detailed(try container.decode(Detailed.self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .name(let name):
            try container.encode(name)
        case .detailed(let detailed):
            try container.encode(detailed)
        }
    }
}

public struct AddonBehaviorHints: Codable, Sendable, Equatable, Hashable {
    public var configurable: Bool
    public var configurationRequired: Bool
    public var adult: Bool
    public var p2p: Bool

    public init(
        configurable: Bool = false,
        configurationRequired: Bool = false,
        adult: Bool = false,
        p2p: Bool = false
    ) {
        self.configurable = configurable
        self.configurationRequired = configurationRequired
        self.adult = adult
        self.p2p = p2p
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        configurable = try container.decodeIfPresent(Bool.self, forKey: .configurable) ?? false
        configurationRequired = try container.decodeIfPresent(Bool.self, forKey: .configurationRequired) ?? false
        adult = try container.decodeIfPresent(Bool.self, forKey: .adult) ?? false
        p2p = try container.decodeIfPresent(Bool.self, forKey: .p2p) ?? false
    }

    private enum CodingKeys: String, CodingKey {
        case configurable, configurationRequired, adult, p2p
    }
}

/// Stremio addon `manifest.json` payload.
public struct AddonManifest: Codable, Sendable, Equatable, Hashable {
    public var id: String
    public var name: String
    public var version: String
    public var description: String?
    public var logo: String?
    public var background: String?
    public var resources: [ResourceDeclaration]
    public var types: [String]
    public var idPrefixes: [String]?
    public var catalogs: [CatalogDefinition]
    public var addonCatalogs: [CatalogDefinition]?
    public var behaviorHints: AddonBehaviorHints

    public init(
        id: String,
        name: String,
        version: String,
        description: String? = nil,
        logo: String? = nil,
        background: String? = nil,
        resources: [ResourceDeclaration] = [],
        types: [String] = [],
        idPrefixes: [String]? = nil,
        catalogs: [CatalogDefinition] = [],
        addonCatalogs: [CatalogDefinition]? = nil,
        behaviorHints: AddonBehaviorHints = AddonBehaviorHints()
    ) {
        self.id = id
        self.name = name
        self.version = version
        self.description = description
        self.logo = logo
        self.background = background
        self.resources = resources
        self.types = types
        self.idPrefixes = idPrefixes
        self.catalogs = catalogs
        self.addonCatalogs = addonCatalogs
        self.behaviorHints = behaviorHints
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, version, description, logo, background
        case resources, types, idPrefixes, catalogs, addonCatalogs, behaviorHints
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        if let string = try? container.decode(String.self, forKey: .version) {
            version = string
        } else if let number = try? container.decode(Double.self, forKey: .version) {
            version = String(number)
        } else {
            version = "0.0.0"
        }
        description = try container.decodeIfPresent(String.self, forKey: .description)
        logo = try container.decodeIfPresent(String.self, forKey: .logo)
        background = try container.decodeIfPresent(String.self, forKey: .background)
        resources = try container.decodeLossyElements(ResourceDeclaration.self, forKey: .resources)
        types = try container.decodeIfPresent([String].self, forKey: .types) ?? []
        idPrefixes = try container.decodeIfPresent([String].self, forKey: .idPrefixes)
        catalogs = try container.decodeLossyElements(CatalogDefinition.self, forKey: .catalogs)
        if container.contains(.addonCatalogs), !(try container.decodeNil(forKey: .addonCatalogs)) {
            addonCatalogs = try container.decodeLossyElements(CatalogDefinition.self, forKey: .addonCatalogs)
        } else {
            addonCatalogs = nil
        }
        behaviorHints = try container.decodeIfPresent(AddonBehaviorHints.self, forKey: .behaviorHints)
            ?? AddonBehaviorHints()
    }
}
