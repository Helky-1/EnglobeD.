import Foundation

/// JSON decoder configured for tolerant Stremio payloads.
public enum StremioJSON {
    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            if let string = try? container.decode(String.self) {
                if let date = makeISO8601(fractional: true).date(from: string)
                    ?? makeISO8601(fractional: false).date(from: string)
                {
                    return date
                }
            }
            if let millis = try? container.decode(Double.self) {
                return Date(timeIntervalSince1970: millis / 1000)
            }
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
        return encoder
    }()

    private static func makeISO8601(fractional: Bool) -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = fractional
            ? [.withInternetDateTime, .withFractionalSeconds]
            : [.withInternetDateTime]
        return formatter
    }
}

/// Decodes an array by skipping elements that fail individually.
public struct LossyArray<Element: Decodable & Sendable>: Decodable, Sendable {
    public let elements: [Element]

    public init(_ elements: [Element] = []) {
        self.elements = elements
    }

    public init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var values: [Element] = []
        while !container.isAtEnd {
            if let value = try? container.decode(Element.self) {
                values.append(value)
            } else {
                _ = try? container.decode(Discarded.self)
            }
        }
        elements = values
    }

    private struct Discarded: Decodable {}
}

extension KeyedDecodingContainer {
    /// Decodes a lossy array, defaulting to empty when the key is missing or null.
    public func decodeLossyArray<T: Decodable & Sendable>(
        _ type: T.Type,
        forKey key: Key
    ) throws -> [T] {
        guard contains(key), !(try decodeNil(forKey: key)) else {
            return []
        }
        return try decode(LossyArray<T>.self, forKey: key).elements
    }
}
