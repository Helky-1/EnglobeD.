import Foundation

/// Normalizes addon transport URLs and builds resource routes.
public enum AddonURL: Sendable {
    /// Compatibility name used by older tests / callers.
    public static func addonBaseURL(from transportURL: String) throws -> URL {
        try baseURL(from: transportURL)
    }

    /// Normalizes a manifest / transport URL.
    /// - `stremio://` → `https://`
    /// - Appends `/manifest.json` when missing
    /// - Trims whitespace; rejects non-http(s) schemes
    public static func normalizeManifestURL(_ raw: String) throws -> URL {
        var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.lowercased().hasPrefix("stremio://") {
            value = "https://" + value.dropFirst("stremio://".count)
        }
        guard var components = URLComponents(string: value) else {
            throw StremioError.invalidURL
        }
        guard let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            throw StremioError.invalidURL
        }
        components.scheme = scheme
        var path = components.percentEncodedPath
        if path.hasSuffix("/") {
            path.removeLast()
        }
        if !path.lowercased().hasSuffix("/manifest.json") {
            path += "/manifest.json"
        }
        components.percentEncodedPath = path
        guard let url = components.url else {
            throw StremioError.invalidURL
        }
        return url
    }

    public static func normalizeManifestURL(_ url: URL) throws -> URL {
        try normalizeManifestURL(url.absoluteString)
    }

    /// Transport URL without `/manifest.json` and without a trailing slash.
    public static func baseURL(from transportURL: String) throws -> URL {
        let normalized = try normalizeManifestURL(transportURL)
        return try baseURL(from: normalized)
    }

    public static func baseURL(from transportURL: URL) throws -> URL {
        guard var components = URLComponents(url: transportURL, resolvingAgainstBaseURL: false) else {
            throw StremioError.invalidURL
        }
        var path = components.percentEncodedPath
        if let range = path.range(of: "/manifest.json", options: [.caseInsensitive, .backwards]) {
            path = String(path[..<range.lowerBound])
        }
        while path.hasSuffix("/") {
            path.removeLast()
        }
        components.percentEncodedPath = path.isEmpty ? "" : path
        components.query = nil
        components.fragment = nil
        guard let url = components.url else {
            throw StremioError.invalidURL
        }
        return url
    }

    public static func catalog(
        base: URL,
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) throws -> URL {
        try resourceURL(base: base, resource: "catalog", type: type, id: id, extra: extra)
    }

    public static func meta(base: URL, type: String, id: String) throws -> URL {
        try resourceURL(base: base, resource: "meta", type: type, id: id)
    }

    public static func stream(base: URL, type: String, id: String) throws -> URL {
        try resourceURL(base: base, resource: "stream", type: type, id: id)
    }

    public static func subtitles(
        base: URL,
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) throws -> URL {
        try resourceURL(base: base, resource: "subtitles", type: type, id: id, extra: extra)
    }

    public static func resourceURL(
        transportURL: String,
        resource: String,
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) throws -> URL {
        let base = try baseURL(from: transportURL)
        return try resourceURL(base: base, resource: resource, type: type, id: id, extra: extra)
    }

    /// Builds `/{resource}/{type}/{id}.json` or `/{resource}/{type}/{id}/{extra}.json`.
    public static func resourceURL(
        base: URL,
        resource: String,
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) throws -> URL {
        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw StremioError.invalidURL
        }
        var path = components.percentEncodedPath
        while path.hasSuffix("/") {
            path.removeLast()
        }
        let encodedType = encodePathSegment(type)
        let encodedID = encodePathSegment(id)
        var suffix = "/\(resource)/\(encodedType)/\(encodedID)"
        if !extra.isEmpty {
            let pairs = extra.keys.sorted().map { key in
                "\(encodeExtraComponent(key))=\(encodeExtraComponent(extra[key] ?? ""))"
            }
            suffix += "/" + pairs.joined(separator: "&")
        }
        suffix += ".json"
        components.percentEncodedPath = path + suffix
        components.query = nil
        components.fragment = nil
        guard let url = components.url else {
            throw StremioError.invalidURL
        }
        return url
    }

    /// Path-segment encoding that keeps `:` intact (e.g. `tt0944947:1:1`, `kitsu:1234`).
    public static func encodePathSegment(_ value: String) -> String {
        var allowed = CharacterSet.urlPathAllowed
        // Keep `:`; strip separators that would break the path structure.
        allowed.remove(charactersIn: "/?#[]@!$&'()*+,;=")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    /// Extra query-style components before `.json` keep `=` / `&` as separators.
    public static func encodeExtraComponent(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}
