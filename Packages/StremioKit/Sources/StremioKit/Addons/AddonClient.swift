import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Client for a single Stremio addon transport URL.
public actor AddonClient {
    public let transportURL: URL
    public let addonID: String?

    private let transport: any HTTPTransport
    private let cache: AddonCache?
    private let logger: any StremioLogger
    private let retryDelayNanoseconds: UInt64
    private let base: URL
    private let invalidURL: Bool

    public init(
        transportURL: URL,
        transport: any HTTPTransport = URLSessionTransport(),
        cache: AddonCache? = nil,
        logger: any StremioLogger = NoOpStremioLogger(),
        addonID: String? = nil,
        retryDelayNanoseconds: UInt64 = 500_000_000
    ) {
        if let normalized = try? AddonURL.normalizeManifestURL(transportURL),
           let base = try? AddonURL.baseURL(from: normalized)
        {
            self.transportURL = normalized
            self.base = base
            self.invalidURL = false
        } else {
            self.transportURL = transportURL
            self.base = transportURL
            self.invalidURL = true
        }
        self.transport = transport
        self.cache = cache
        self.logger = logger
        self.addonID = addonID
        self.retryDelayNanoseconds = retryDelayNanoseconds
    }

    public init(
        transportURL: String,
        transport: any HTTPTransport = URLSessionTransport(),
        cache: AddonCache? = nil,
        logger: any StremioLogger = NoOpStremioLogger(),
        addonID: String? = nil,
        retryDelayNanoseconds: UInt64 = 500_000_000
    ) {
        let url = (try? AddonURL.normalizeManifestURL(transportURL))
            ?? URL(string: transportURL)
            ?? URL(string: "https://invalid.local")!
        self.init(
            transportURL: url,
            transport: transport,
            cache: cache,
            logger: logger,
            addonID: addonID,
            retryDelayNanoseconds: retryDelayNanoseconds
        )
    }

    public func manifest(forceRefresh: Bool = false) async throws -> AddonManifest {
        try ensureValid()
        let url = transportURL
        if !forceRefresh, let cached = await cache?.value(for: url, kind: .manifest) {
            return try decode(AddonManifest.self, from: cached, context: "manifest cache")
        }
        let data = try await get(url, timeout: 10, emptyOn404: false)
        await cache?.store(data, for: url, kind: .manifest)
        return try decode(AddonManifest.self, from: data, context: "manifest")
    }

    public func catalog(
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) async throws -> [MetaPreview] {
        try ensureValid()
        let url = try AddonURL.catalog(base: base, type: type, id: id, extra: extra)
        if let cached = await cache?.value(for: url, kind: .catalog) {
            return try decode(CatalogResponse.self, from: cached, context: "catalog cache").metas
        }
        let data = try await get(url, timeout: 10, emptyOn404: false)
        await cache?.store(data, for: url, kind: .catalog)
        return try decode(CatalogResponse.self, from: data, context: "catalog").metas
    }

    public func meta(type: String, id: String) async throws -> MetaDetail {
        try ensureValid()
        let url = try AddonURL.meta(base: base, type: type, id: id)
        if let cached = await cache?.value(for: url, kind: .meta) {
            return try decode(MetaResponse.self, from: cached, context: "meta cache").meta
        }
        guard let data = try await getOptional(url, timeout: 10) else {
            throw StremioError.http(status: 404)
        }
        await cache?.store(data, for: url, kind: .meta)
        return try decode(MetaResponse.self, from: data, context: "meta").meta
    }

    public func streams(type: String, id: String) async throws -> [Stream] {
        try ensureValid()
        let url = try AddonURL.stream(base: base, type: type, id: id)
        guard let data = try await getOptional(url, timeout: 6) else {
            return []
        }
        let decoded = try decode(StreamsResponse.self, from: data, context: "streams")
        let addon = addonID ?? ""
        return decoded.streams.enumerated().map { index, stream in
            stream.withStableID(addonID: addon, index: index)
        }
    }

    public func subtitles(
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) async throws -> [SubtitleItem] {
        try ensureValid()
        let url = try AddonURL.subtitles(base: base, type: type, id: id, extra: extra)
        guard let data = try await getOptional(url, timeout: 10) else {
            return []
        }
        return try decode(SubtitlesResponse.self, from: data, context: "subtitles").subtitles
    }

    // MARK: - Private

    private func ensureValid() throws {
        if invalidURL { throw StremioError.invalidURL }
    }

    private func getOptional(_ url: URL, timeout: TimeInterval) async throws -> Data? {
        let data = try await get(url, timeout: timeout, emptyOn404: true)
        return data.isEmpty ? nil : data
    }

    private func get(_ url: URL, timeout: TimeInterval, emptyOn404: Bool) async throws -> Data {
        try Task.checkCancellation()
        var attempt = 0
        var lastError: StremioError?
        while attempt < 2 {
            attempt += 1
            do {
                var request = URLRequest(url: url, timeoutInterval: timeout)
                request.httpMethod = "GET"
                request.setValue("application/json", forHTTPHeaderField: "Accept")
                let (data, response) = try await transport.sendChecked(request)
                let status = response.statusCode
                if status == 404 {
                    if emptyOn404 { return Data() }
                    throw StremioError.http(status: 404)
                }
                if (200..<300).contains(status) {
                    return data
                }
                if attempt == 1, status == 429 || (500..<600).contains(status) {
                    lastError = .http(status: status)
                    logger.warning("Addon \(url.absoluteString) returned \(status); retrying once")
                    try await Task.sleep(nanoseconds: retryDelayNanoseconds)
                    continue
                }
                throw StremioError.http(status: status)
            } catch is CancellationError {
                throw StremioError.cancelled
            } catch let error as StremioError {
                if case .http(status: 404) = error {
                    throw error
                }
                if attempt == 1, isRetryable(error) {
                    lastError = error
                    try await Task.sleep(nanoseconds: retryDelayNanoseconds)
                    continue
                }
                throw wrapAddon(error)
            } catch {
                let mapped = StremioError.network(.unknown)
                if attempt == 1 {
                    lastError = mapped
                    try await Task.sleep(nanoseconds: retryDelayNanoseconds)
                    continue
                }
                throw wrapAddon(mapped)
            }
        }
        throw wrapAddon(lastError ?? .network(.unknown))
    }

    private func isRetryable(_ error: StremioError) -> Bool {
        switch error {
        case .network, .timeout:
            return true
        case .http(let status):
            return status == 429 || (500..<600).contains(status)
        default:
            return false
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data, context: String) throws -> T {
        if data.isEmpty {
            throw StremioError.http(status: 404)
        }
        do {
            return try StremioJSON.decoder.decode(type, from: data)
        } catch {
            throw wrapAddon(StremioError.decoding(context: context))
        }
    }

    private func wrapAddon(_ error: StremioError) -> StremioError {
        if case .addon = error { return error }
        let id = addonID ?? transportURL.absoluteString
        return .addon(id: id, underlying: error.errorDescription ?? "unknown")
    }
}
