import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Client for a single Stremio addon transport URL.
public actor AddonClient {
    public static let defaultTimeout: TimeInterval = 10

    public let transportURL: String
    private let transport: any HTTPTransport
    private let timeout: TimeInterval
    private var cachedManifest: AddonManifest?

    public init(
        transportURL: String,
        transport: any HTTPTransport = URLSessionTransport(),
        timeout: TimeInterval = AddonClient.defaultTimeout
    ) {
        self.transportURL = transportURL
        self.transport = transport
        self.timeout = timeout
    }

    public func manifest(forceRefresh: Bool = false) async throws -> AddonManifest {
        try Task.checkCancellation()
        if !forceRefresh, let cachedManifest {
            return cachedManifest
        }
        let url = try AddonURLBuilder.manifestURL(transportURL: transportURL)
        let data = try await get(url)
        do {
            let decoded = try StremioJSON.decoder.decode(AddonManifest.self, from: data)
            cachedManifest = decoded
            return decoded
        } catch {
            throw StremioError.decoding(error.localizedDescription)
        }
    }

    public func catalog(
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) async throws -> [MetaPreview] {
        try Task.checkCancellation()
        let url = try AddonURLBuilder.resourceURL(
            transportURL: transportURL,
            resource: "catalog",
            type: type,
            id: id,
            extra: extra
        )
        let data = try await get(url)
        do {
            return try StremioJSON.decoder.decode(CatalogResponse.self, from: data).metas
        } catch {
            throw StremioError.decoding(error.localizedDescription)
        }
    }

    public func meta(type: String, id: String) async throws -> MetaDetail {
        try Task.checkCancellation()
        let url = try AddonURLBuilder.resourceURL(
            transportURL: transportURL,
            resource: "meta",
            type: type,
            id: id
        )
        let data = try await get(url)
        do {
            return try StremioJSON.decoder.decode(MetaResponse.self, from: data).meta
        } catch {
            throw StremioError.decoding(error.localizedDescription)
        }
    }

    public func streams(type: String, id: String) async throws -> [Stream] {
        try Task.checkCancellation()
        let url = try AddonURLBuilder.resourceURL(
            transportURL: transportURL,
            resource: "stream",
            type: type,
            id: id
        )
        let data = try await get(url)
        do {
            return try StremioJSON.decoder.decode(StreamsResponse.self, from: data).streams
        } catch {
            throw StremioError.decoding(error.localizedDescription)
        }
    }

    public func subtitles(
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) async throws -> [SubtitleItem] {
        try Task.checkCancellation()
        let url = try AddonURLBuilder.resourceURL(
            transportURL: transportURL,
            resource: "subtitles",
            type: type,
            id: id,
            extra: extra
        )
        let data = try await get(url)
        do {
            return try StremioJSON.decoder.decode(SubtitlesResponse.self, from: data).subtitles
        } catch {
            throw StremioError.decoding(error.localizedDescription)
        }
    }

    /// Whether this addon advertises support for a resource/type/idPrefix combo.
    public func supports(
        resource: String,
        type: String,
        idPrefix: String
    ) async throws -> Bool {
        let manifest = try await manifest()
        return Self.supports(manifest: manifest, resource: resource, type: type, idPrefix: idPrefix)
    }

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
        guard types.contains(type) else { return false }

        let prefixes = entry.overrideIdPrefixes ?? manifest.idPrefixes
        guard let prefixes else {
            // No idPrefixes declared → all ids accepted for matching types.
            return true
        }
        if prefixes.isEmpty { return true }
        return prefixes.contains { idPrefix.hasPrefix($0) || $0 == idPrefix }
    }

    private func get(_ url: URL) async throws -> Data {
        try Task.checkCancellation()
        let request = HTTPRequest(method: "GET", url: url, timeout: timeout)
        do {
            let response = try await transport.perform(request)
            try Task.checkCancellation()
            guard (200..<300).contains(response.statusCode) else {
                throw StremioError.unexpectedStatus(response.statusCode)
            }
            return response.data
        } catch is CancellationError {
            throw StremioError.cancelled
        } catch let error as StremioError {
            throw error
        } catch {
            throw StremioError.network(error.localizedDescription)
        }
    }
}
