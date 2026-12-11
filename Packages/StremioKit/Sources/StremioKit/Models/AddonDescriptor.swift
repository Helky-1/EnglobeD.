import Foundation

public struct AddonFlags: Codable, Sendable, Equatable, Hashable {
    public var official: Bool?
    public var protected: Bool?

    public init(official: Bool? = nil, protected: Bool? = nil) {
        self.official = official
        self.protected = protected
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        official = try container.decodeIfPresent(Bool.self, forKey: .official)
        protected = try container.decodeIfPresent(Bool.self, forKey: .protected)
    }

    private enum CodingKeys: String, CodingKey {
        case official, protected
    }
}

/// User-installed addon descriptor (transport URL + manifest).
public struct AddonDescriptor: Codable, Sendable, Equatable, Hashable {
    /// Absolute transport URL string (API / preference identity).
    public var transportUrl: String
    public var transportName: String?
    public var manifest: AddonManifest
    public var flags: AddonFlags?

    public init(
        transportUrl: String,
        transportName: String? = nil,
        manifest: AddonManifest,
        flags: AddonFlags? = nil
    ) {
        self.transportUrl = transportUrl
        self.transportName = transportName
        self.manifest = manifest
        self.flags = flags
    }

    public init(
        transportUrl: URL,
        transportName: String? = nil,
        manifest: AddonManifest,
        flags: AddonFlags? = nil
    ) {
        self.init(
            transportUrl: transportUrl.absoluteString,
            transportName: transportName,
            manifest: manifest,
            flags: flags
        )
    }

    private enum CodingKeys: String, CodingKey {
        case transportUrl, transportName, manifest, flags
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let string = try? container.decode(String.self, forKey: .transportUrl) {
            transportUrl = string
        } else if let url = try? container.decode(URL.self, forKey: .transportUrl) {
            transportUrl = url.absoluteString
        } else {
            throw DecodingError.dataCorruptedError(
                forKey: .transportUrl,
                in: container,
                debugDescription: "Missing transportUrl"
            )
        }
        transportName = try container.decodeIfPresent(String.self, forKey: .transportName)
        manifest = try container.decode(AddonManifest.self, forKey: .manifest)
        flags = try container.decodeIfPresent(AddonFlags.self, forKey: .flags)
    }

    /// Parsed transport URL when the string is valid.
    public var transportURL: URL? {
        URL(string: transportUrl)
    }

    /// Transport URL without `/manifest.json` and without a trailing slash.
    public var baseURL: URL {
        (try? AddonURL.baseURL(from: transportUrl))
            ?? transportURL
            ?? URL(string: "https://invalid.local")!
    }
}
