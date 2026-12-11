import Foundation

public struct LibraryItemState: Codable, Sendable, Equatable {
    public var lastWatched: String?
    public var timeWatched: Int64
    public var timeOffset: Int64
    public var overallTimeWatched: Int64
    public var timesWatched: Int
    public var flaggedWatched: Int
    public var duration: Int64
    public var videoId: String?
    public var watched: String?

    public init(
        lastWatched: String? = nil,
        timeWatched: Int64 = 0,
        timeOffset: Int64 = 0,
        overallTimeWatched: Int64 = 0,
        timesWatched: Int = 0,
        flaggedWatched: Int = 0,
        duration: Int64 = 0,
        videoId: String? = nil,
        watched: String? = nil
    ) {
        self.lastWatched = lastWatched
        self.timeWatched = timeWatched
        self.timeOffset = timeOffset
        self.overallTimeWatched = overallTimeWatched
        self.timesWatched = timesWatched
        self.flaggedWatched = flaggedWatched
        self.duration = duration
        self.videoId = videoId
        self.watched = watched
    }

    private enum CodingKeys: String, CodingKey {
        case lastWatched, timeWatched, timeOffset, overallTimeWatched
        case timesWatched, flaggedWatched, duration, watched
        case videoId = "video_id"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        lastWatched = try container.decodeIfPresent(String.self, forKey: .lastWatched)
        timeWatched = try container.decodeIfPresent(Int64.self, forKey: .timeWatched) ?? 0
        timeOffset = try container.decodeIfPresent(Int64.self, forKey: .timeOffset) ?? 0
        overallTimeWatched = try container.decodeIfPresent(Int64.self, forKey: .overallTimeWatched) ?? 0
        timesWatched = try container.decodeIfPresent(Int.self, forKey: .timesWatched) ?? 0
        flaggedWatched = try container.decodeIfPresent(Int.self, forKey: .flaggedWatched) ?? 0
        duration = try container.decodeIfPresent(Int64.self, forKey: .duration) ?? 0
        videoId = try container.decodeIfPresent(String.self, forKey: .videoId)
        watched = try container.decodeIfPresent(String.self, forKey: .watched)
    }
}

public struct LibraryItem: Codable, Sendable, Equatable {
    public var id: String
    public var name: String
    public var type: String
    public var poster: String?
    public var ctime: String?
    public var mtime: String?
    public var removed: Bool
    public var temp: Bool
    public var state: LibraryItemState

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
        self.id = id
        self.name = name
        self.type = type
        self.poster = poster
        self.ctime = ctime
        self.mtime = mtime
        self.removed = removed
        self.temp = temp
        self.state = state
    }

    private enum CodingKeys: String, CodingKey {
        case id = "_id"
        case name, type, poster
        case ctime = "_ctime"
        case mtime = "_mtime"
        case removed, temp, state
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
        type = try container.decodeIfPresent(String.self, forKey: .type) ?? ""
        poster = try container.decodeIfPresent(String.self, forKey: .poster)
        ctime = try container.decodeIfPresent(String.self, forKey: .ctime)
        mtime = try container.decodeIfPresent(String.self, forKey: .mtime)
        removed = try container.decodeIfPresent(Bool.self, forKey: .removed) ?? false
        temp = try container.decodeIfPresent(Bool.self, forKey: .temp) ?? false
        state = try container.decodeIfPresent(LibraryItemState.self, forKey: .state)
            ?? LibraryItemState()
    }
}
