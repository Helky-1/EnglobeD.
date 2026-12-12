import Foundation

/// Tolerant ISO-8601 date helpers for Stremio payloads.
public enum StremioDates: Sendable {
    /// Parses ISO-8601 with or without fractional seconds and with `Z`.
    /// Returns `nil` for invalid values — never throws.
    public static func parseISO8601(_ string: String?) -> Date? {
        guard let raw = string?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        if let date = fractionalFormatter.date(from: raw) {
            return date
        }
        if let date = plainFormatter.date(from: raw) {
            return date
        }
        // Some payloads omit the timezone; try appending Z.
        if !raw.hasSuffix("Z"), !raw.contains("+"), raw.split(separator: "-").count >= 3 {
            return parseISO8601(raw + "Z")
        }
        return nil
    }

    /// Decodes an optional date from a keyed container; invalid → `nil`.
    public static func decodeOptionalDate<Key: CodingKey>(
        from container: KeyedDecodingContainer<Key>,
        forKey key: Key
    ) -> Date? {
        guard container.contains(key) else { return nil }
        // `decodeNil` throws when the key is absent; treat a failed probe as non-nil.
        if (try? container.decodeNil(forKey: key)) == true {
            return nil
        }
        if let string = try? container.decode(String.self, forKey: key) {
            return parseISO8601(string)
        }
        if let millis = try? container.decode(Double.self, forKey: key) {
            // Heuristic: values > 10_000_000_000 are milliseconds.
            if millis > 10_000_000_000 {
                return Date(timeIntervalSince1970: millis / 1000)
            }
            return Date(timeIntervalSince1970: millis)
        }
        return nil
    }

    private static let fractionalFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let plainFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}

/// Shared JSON coder for StremioKit.
public enum StremioJSON {
    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            if let string = try? container.decode(String.self),
               let date = StremioDates.parseISO8601(string)
            {
                return date
            }
            if let millis = try? container.decode(Double.self) {
                if millis > 10_000_000_000 {
                    return Date(timeIntervalSince1970: millis / 1000)
                }
                return Date(timeIntervalSince1970: millis)
            }
            // Required Date fields that are invalid still need a value; use distantPast
            // only when the key is non-optional. Prefer optional Date? + StremioDates.
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported date value"
            )
        }
        return decoder
    }()

    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()
}
