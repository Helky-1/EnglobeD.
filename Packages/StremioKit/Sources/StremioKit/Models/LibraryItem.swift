import Foundation

public struct LibraryItemState: Codable, Sendable, Equatable {
    /// Raw ISO-8601 (or other) string from the API; invalid values stay as raw text.
    public var lastWatched: String?
    public var timeWatched: Int64
    public var timeOffset: Int64
    public var overallTimeWatched: Int64
    public var timesWatched: Int
    public var flaggedWatched: Int
    public var duration: Int64
    public var video_id: String?
    public var watched: String?
    public var noNotif: Bool

    public init(
        lastWatched: String? = nil,
        timeWatched: Int64 = 0,
        timeOffset: Int64 = 0,
        overallTimeWatched: Int64 = 0,
        timesWatched: Int = 0,
        flaggedWatched: Int = 0,
        duration: Int64 = 0,
        video_id: String? = nil,
        watched: String? = nil,
        noNotif: Bool = false
    ) {
        self.lastWatched = lastWatched
        self.timeWatched = timeWatched
        self.timeOffset = timeOffset
        self.overallTimeWatched = overallTimeWatched
        self.timesWatched = timesWatched
        self.flaggedWatched = flaggedWatched
        self.duration = duration
        self.video_id = video_id
        self.watched = watched
        self.noNotif = noNotif
    }

    private enum CodingKeys: String, CodingKey {
        case lastWatched, timeWatched, timeOffset, overallTimeWatched
        case timesWatched, flaggedWatched, duration, watched, noNotif
        case video_id
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let string = try? container.decodeIfPresent(String.self, forKey: .lastWatched) {
            // Tolerant: keep raw string even if not parseable as a date.
            lastWatched = string
            _ = StremioDates.parseISO8601(string)
        } else if let date = StremioDates.decodeOptionalDate(from: container, forKey: .lastWatched) {
            lastWatched = ISO8601DateFormatter().string(from: date)
        } else {
            lastWatched = nil
        }
        timeWatched = container.decodeFlexibleInt64(forKey: .timeWatched) ?? 0
        timeOffset = container.decodeFlexibleInt64(forKey: .timeOffset) ?? 0
        overallTimeWatched = container.decodeFlexibleInt64(forKey: .overallTimeWatched) ?? 0
        timesWatched = container.decodeFlexibleInt(forKey: .timesWatched) ?? 0
        flaggedWatched = container.decodeFlexibleInt(forKey: .flaggedWatched) ?? 0
        duration = container.decodeFlexibleInt64(forKey: .duration) ?? 0
        video_id = try container.decodeIfPresent(String.self, forKey: .video_id)
        watched = try container.decodeIfPresent(String.self, forKey: .watched)
        noNotif = try container.decodeIfPresent(Bool.self, forKey: .noNotif) ?? false
    }

    public var lastWatchedDate: Date? {
        StremioDates.parseISO8601(lastWatched)
    }

    public var videoId: String? {
        get { video_id }
        set { video_id = newValue }
    }
}

/// Library datastore item. Unknown JSON keys are preserved for round-trip `datastorePut`.
public struct LibraryItem: Codable, Sendable, Equatable {
    public var _id: String
    public var name: String
    public var type: String
    public var poster: String?
    public var posterShape: String?
    public var removed: Bool
    public var temp: Bool
    public var _ctime: String?
    public var _mtime: String?
    public var state: LibraryItemState
    public var behaviorHints: [String: JSONValue]?
    /// Unknown top-level fields preserved across encode/decode.
    public var extras: [String: JSONValue]

    public init(
        _id: String,
        name: String,
        type: String,
        poster: String? = nil,
        posterShape: String? = nil,
        removed: Bool = false,
        temp: Bool = false,
        _ctime: String? = nil,
        _mtime: String? = nil,
        state: LibraryItemState = LibraryItemState(),
        behaviorHints: [String: JSONValue]? = nil,
        extras: [String: JSONValue] = [:]
    ) {
        self._id = _id
        self.name = name
        self.type = type
        self.poster = poster
        self.posterShape = posterShape
        self.removed = removed
        self.temp = temp
        self._ctime = _ctime
        self._mtime = _mtime
        self.state = state
        self.behaviorHints = behaviorHints
        self.extras = extras
    }

    /// Compatibility initializer used by ProviderStremio.
    public init(
        id: String,
        name: String,
        type: String,
        poster: String? = nil,
        ctime: String? = nil,
        mtime: String? = nil,
        removed: Bool = false,
        temp: Bool = false,
        state: LibraryItemState = LibraryItemState()
    ) {
        self.init(
            _id: id,
            name: name,
            type: type,
            poster: poster,
            removed: removed,
            temp: temp,
            _ctime: ctime,
            _mtime: mtime,
            state: state
        )
    }

    public var id: String {
        get { _id }
        set { _id = newValue }
    }

    public var ctime: String? {
        get { _ctime }
        set { _ctime = newValue }
    }

    public var mtime: String? {
        get { _mtime }
        set { _mtime = newValue }
    }

    public var ctimeDate: Date? { StremioDates.parseISO8601(_ctime) }
    public var mtimeDate: Date? { StremioDates.parseISO8601(_mtime) }

    private static let knownKeys: Set<String> = [
        "_id", "name", "type", "poster", "posterShape", "removed", "temp",
        "_ctime", "_mtime", "state", "behaviorHints",
    ]

    private enum CodingKeys: String, CodingKey {
        case _id, name, type, poster, posterShape, removed, temp
        case _ctime, _mtime, state, behaviorHints
    }

    private struct DynamicKey: CodingKey {
        var stringValue: String
        init?(stringValue: String) { self.stringValue = stringValue }
        var intValue: Int? { nil }
        init?(intValue: Int) { nil }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        _id = try container.decode(String.self, forKey: ._id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        type = try container.decodeIfPresent(String.self, forKey: .type) ?? ""
        poster = try container.decodeIfPresent(String.self, forKey: .poster)
        posterShape = try container.decodeIfPresent(String.self, forKey: .posterShape)
        removed = try container.decodeIfPresent(Bool.self, forKey: .removed) ?? false
        temp = try container.decodeIfPresent(Bool.self, forKey: .temp) ?? false
        if let string = try? container.decodeIfPresent(String.self, forKey: ._ctime) {
            _ctime = string
            _ = StremioDates.parseISO8601(string)
        } else if let date = StremioDates.decodeOptionalDate(from: container, forKey: ._ctime) {
            _ctime = ISO8601DateFormatter().string(from: date)
        } else {
            _ctime = nil
        }
        if let string = try? container.decodeIfPresent(String.self, forKey: ._mtime) {
            _mtime = string
            _ = StremioDates.parseISO8601(string)
        } else if let date = StremioDates.decodeOptionalDate(from: container, forKey: ._mtime) {
            _mtime = ISO8601DateFormatter().string(from: date)
        } else {
            _mtime = nil
        }
        state = try container.decodeIfPresent(LibraryItemState.self, forKey: .state)
            ?? LibraryItemState()
        behaviorHints = try container.decodeIfPresent([String: JSONValue].self, forKey: .behaviorHints)

        let dynamic = try decoder.container(keyedBy: DynamicKey.self)
        var unknown: [String: JSONValue] = [:]
        for key in dynamic.allKeys where !Self.knownKeys.contains(key.stringValue) {
            if let value = try? dynamic.decode(JSONValue.self, forKey: key) {
                unknown[key.stringValue] = value
            }
        }
        extras = unknown
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(_id, forKey: ._id)
        try container.encode(name, forKey: .name)
        try container.encode(type, forKey: .type)
        try container.encodeIfPresent(poster, forKey: .poster)
        try container.encodeIfPresent(posterShape, forKey: .posterShape)
        try container.encode(removed, forKey: .removed)
        try container.encode(temp, forKey: .temp)
        try container.encodeIfPresent(_ctime, forKey: ._ctime)
        try container.encodeIfPresent(_mtime, forKey: ._mtime)
        try container.encode(state, forKey: .state)
        try container.encodeIfPresent(behaviorHints, forKey: .behaviorHints)

        var dynamic = encoder.container(keyedBy: DynamicKey.self)
        for (key, value) in extras {
            guard let codingKey = DynamicKey(stringValue: key) else { continue }
            try dynamic.encode(value, forKey: codingKey)
        }
    }
}
