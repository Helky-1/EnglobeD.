import Foundation

/// Builds Stremio addon resource URLs from a transport base.
public enum AddonURLBuilder: Sendable {
    /// Strips a trailing `/manifest.json` (and optional query) from a transport URL.
    public static func addonBaseURL(from transportURL: String) throws -> URL {
        var raw = transportURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.hasSuffix("/") {
            raw.removeLast()
        }
        if let range = raw.range(of: "/manifest.json", options: [.caseInsensitive, .backwards]) {
            raw = String(raw[..<range.lowerBound])
        }
        guard let url = URL(string: raw), url.scheme != nil else {
            throw StremioError.invalidURL(transportURL)
        }
        return url
    }

    public static func manifestURL(transportURL: String) throws -> URL {
        let base = try addonBaseURL(from: transportURL)
        return base.appendingPathComponent("manifest.json")
    }

    /// Encodes a resource path: `/resource/type/id.json` or `/resource/type/id/extra.json`.
    public static func resourceURL(
        transportURL: String,
        resource: String,
        type: String,
        id: String,
        extra: [String: String] = [:]
    ) throws -> URL {
        let base = try addonBaseURL(from: transportURL)
        var path = base.path
        if path.hasSuffix("/") {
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
        guard var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw StremioError.invalidURL(transportURL)
        }
        // Use percentEncodedPath so pre-encoded segments (e.g. `:`) are not double-encoded.
        let encodedBasePath = components.percentEncodedPath.isEmpty
            ? path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
            : components.percentEncodedPath
        let normalizedBase = encodedBasePath.hasSuffix("/")
            ? String(encodedBasePath.dropLast())
            : encodedBasePath
        components.percentEncodedPath = normalizedBase + suffix
        components.percentEncodedQuery = nil
        components.fragment = nil
        guard let url = components.url else {
            throw StremioError.invalidURL(transportURL)
        }
        return url
    }

    /// Path-segment encoding (RFC 3986) so `tt0944947:1:1` becomes `tt0944947%3A1%3A1`.
    public static func encodePathSegment(_ value: String) -> String {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: ":/?#[]@!$&'()*+,;=")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    /// Extra query-style components before `.json` keep `=` / `&` as separators.
    public static func encodeExtraComponent(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}
