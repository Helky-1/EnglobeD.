import Foundation

/// Manifest resource: either a short name string or a full object.
public enum AddonResource: Codable, Sendable, Equatable {
    case name(String)
    case detailed(Detailed)

    public struct Detailed: Codable, Sendable, Equatable {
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

public struct CatalogExtra: Codable, Sendable, Equatable {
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
        optionsLimit = try container.decodeIfPresent(Int.self, forKey: .optionsLimit)
    }
}

public struct AddonCatalog: Codable, Sendable, Equatable {
    public var type: String
    public var id: String
    public var name: String?
    public var extra: [CatalogExtra]

    public init(type: String, id: String, name: String? = nil, extra: [CatalogExtra] = []) {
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
            extra = try container.decodeLossyArray(CatalogExtra.self, forKey: .extra)
        } else {
            let supported = try container.decodeIfPresent([String].self, forKey: .extraSupported) ?? []
            let required = Set(try container.decodeIfPresent([String].self, forKey: .extraRequired) ?? [])
            extra = supported.map { CatalogExtra(name: $0, isRequired: required.contains($0)) }
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type, forKey: .type)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encode(extra, forKey: .extra)
    }
}

public struct AddonBehaviorHints: Codable, Sendable, Equatable {
    public var configurable: Bool
    public var configurationRequired: Bool

    public init(configurable: Bool = false, configurationRequired: Bool = false) {
        self.configurable = configurable
        self.configurationRequired = configurationRequired
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        configurable = try container.decodeIfPresent(Bool.self, forKey: .configurable) ?? false
        configurationRequired = try container.decodeIfPresent(Bool.self, forKey: .configurationRequired) ?? false
    }

    private enum CodingKeys: String, CodingKey {
        case configurable, configurationRequired
    }
}

/// Stremio addon `manifest.json` payload.
public struct AddonManifest: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    public var version: String
    public var description: String?
    public var resources: [AddonResource]
    public var types: [String]
    public var idPrefixes: [String]?
    public var catalogs: [AddonCatalog]
    public var behaviorHints: AddonBehaviorHints
    public var logo: String?
    public var background: String?

    public init(
        id: String,
        name: String,
        version: String,
        description: String? = nil,
        resources: [AddonResource] = [],
        types: [String] = [],
        idPrefixes: [String]? = nil,
        catalogs: [AddonCatalog] = [],
        behaviorHints: AddonBehaviorHints = AddonBehaviorHints(),
        logo: String? = nil,
        background: String? = nil
    ) {
        self.id = id
        self.name = name
        self.version = version
        self.description = description
        self.resources = resources
        self.types = types
        self.idPrefixes = idPrefixes
        self.catalogs = catalogs
        self.behaviorHints = behaviorHints
        self.logo = logo
        self.background = background
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, version, description, resources, types, idPrefixes
        case catalogs, behaviorHints, logo, background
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
        resources = try container.decodeLossyArray(AddonResource.self, forKey: .resources)
        types = try container.decodeIfPresent([String].self, forKey: .types) ?? []
        idPrefixes = try container.decodeIfPresent([String].self, forKey: .idPrefixes)
        catalogs = try container.decodeLossyArray(AddonCatalog.self, forKey: .catalogs)
        behaviorHints = try container.decodeIfPresent(AddonBehaviorHints.self, forKey: .behaviorHints)
            ?? AddonBehaviorHints()
        logo = try container.decodeIfPresent(String.self, forKey: .logo)
        background = try container.decodeIfPresent(String.self, forKey: .background)
    }
}

/// User-installed addon descriptor (transport URL + manifest).
public struct AddonDescriptor: Codable, Sendable, Equatable {
    public var transportUrl: String
    public var transportName: String?
    public var manifest: AddonManifest

    public init(transportUrl: String, transportName: String? = nil, manifest: AddonManifest) {
        self.transportUrl = transportUrl
        self.transportName = transportName
        self.manifest = manifest
    }
}
