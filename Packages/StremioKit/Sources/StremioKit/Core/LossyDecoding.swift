import Foundation

/// Decodes an array by skipping elements that fail individually.
public struct LossyArray<Element: Decodable & Sendable>: Decodable, Sendable {
    public let elements: [Element]
    /// Count of elements that failed to decode (for tests / diagnostics).
    public let skippedCount: Int

    public init(_ elements: [Element] = [], skippedCount: Int = 0) {
        self.elements = elements
        self.skippedCount = skippedCount
    }

    public init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var values: [Element] = []
        var skipped = 0
        while !container.isAtEnd {
            do {
                let wrapper = try container.decode(LossyElement<Element>.self)
                if let value = wrapper.value {
                    values.append(value)
                } else {
                    skipped += 1
                }
            } catch {
                skipped += 1
                // Advance past a wholly unreadable element if possible.
                _ = try? container.decode(Discarded.self)
            }
        }
        elements = values
        skippedCount = skipped
    }

    private struct Discarded: Decodable {}
}

/// Captures `try?` decoding of a single array element.
struct LossyElement<Element: Decodable>: Decodable {
    let value: Element?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        value = try? container.decode(Element.self)
    }
}

extension KeyedDecodingContainer {
    /// Decodes a lossy array, defaulting to empty when the key is missing or null.
    public func decodeLossyArray<T: Decodable & Sendable>(
        _ type: T.Type,
        forKey key: Key
    ) throws -> LossyArray<T> {
        guard contains(key), !(try decodeNil(forKey: key)) else {
            return LossyArray()
        }
        return try decode(LossyArray<T>.self, forKey: key)
    }

    public func decodeLossyElements<T: Decodable & Sendable>(
        _ type: T.Type,
        forKey key: Key
    ) throws -> [T] {
        try decodeLossyArray(type, forKey: key).elements
    }
}

/// Decodes Int-like JSON that may arrive as Int, Double, or numeric String.
@propertyWrapper
public struct FlexibleInt: Codable, Sendable, Equatable, Hashable {
    public var wrappedValue: Int?

    public init(wrappedValue: Int?) {
        self.wrappedValue = wrappedValue
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            wrappedValue = nil
            return
        }
        if let intValue = try? container.decode(Int.self) {
            wrappedValue = intValue
            return
        }
        if let doubleValue = try? container.decode(Double.self) {
            wrappedValue = Int(doubleValue)
            return
        }
        if let stringValue = try? container.decode(String.self) {
            if let intValue = Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines)) {
                wrappedValue = intValue
                return
            }
            if let doubleValue = Double(stringValue) {
                wrappedValue = Int(doubleValue)
                return
            }
        }
        wrappedValue = nil
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let wrappedValue {
            try container.encode(wrappedValue)
        } else {
            try container.encodeNil()
        }
    }
}

/// Decodes Int64-like JSON that may arrive as Int, Double, or numeric String.
@propertyWrapper
public struct FlexibleInt64: Codable, Sendable, Equatable, Hashable {
    public var wrappedValue: Int64?

    public init(wrappedValue: Int64?) {
        self.wrappedValue = wrappedValue
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            wrappedValue = nil
            return
        }
        if let intValue = try? container.decode(Int64.self) {
            wrappedValue = intValue
            return
        }
        if let doubleValue = try? container.decode(Double.self) {
            wrappedValue = Int64(doubleValue)
            return
        }
        if let stringValue = try? container.decode(String.self) {
            let trimmed = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if let intValue = Int64(trimmed) {
                wrappedValue = intValue
                return
            }
            if let doubleValue = Double(trimmed) {
                wrappedValue = Int64(doubleValue)
                return
            }
        }
        wrappedValue = nil
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let wrappedValue {
            try container.encode(wrappedValue)
        } else {
            try container.encodeNil()
        }
    }
}

extension KeyedDecodingContainer {
    func decodeFlexibleInt(forKey key: Key) -> Int? {
        if let value = try? decode(FlexibleInt.self, forKey: key) {
            return value.wrappedValue
        }
        return nil
    }

    func decodeFlexibleInt64(forKey key: Key) -> Int64? {
        if let value = try? decode(FlexibleInt64.self, forKey: key) {
            return value.wrappedValue
        }
        return nil
    }
}
