import CoreModels
import CoreNetworking
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// MARK: - IntroDB (introdb.app)

/// Keyless skip markers from [IntroDB](https://introdb.app).
///
/// Real `GET /segments` payloads (captured 2026-12-12) carry `intro` / `recap` /
/// `outro` / `post_credits` objects with `start_ms` / `end_ms` (and matching
/// `*_sec`), or `null` when absent. An unknown IMDb id answers **200** with all
/// segments `null` — not 404. A malformed id answers **400**.
enum IntroDBClient {
    static let baseURL = URL(string: "https://api.introdb.app")!

    /// Wire shape aligned on live IntroDB JSON. Times are optional so an open
    /// start (from 0) or open end (to EOF) can be resolved once duration is known.
    struct Response: Decodable, Equatable, Sendable {
        struct Segment: Decodable, Equatable, Sendable {
            let start_ms: Double?
            let end_ms: Double?
            let start_sec: Double?
            let end_sec: Double?
            let confidence: Double?
            let submission_count: Int?
            let updated_at: String?

            /// Milliseconds prefer the explicit `*_ms` fields; `*_sec` is a fallback
            /// only when ms is absent (never invent a value).
            var startMilliseconds: Double? { start_ms ?? start_sec.map { $0 * 1000 } }
            var endMilliseconds: Double? { end_ms ?? end_sec.map { $0 * 1000 } }
        }

        let imdb_id: String?
        let media_type: String?
        let is_movie: Bool?
        let season: Int?
        let episode: Int?
        let intro: Segment?
        let recap: Segment?
        let outro: Segment?
        let post_credits: Segment?
        let no_intro: Bool?
        let no_recap: Bool?
        let no_outro: Bool?
    }

    /// Stable lookup key for in-flight coalescing / selective cancellation.
    static func requestKey(for query: CommunitySkipMarkerQuery) -> String? {
        url(for: query)?.absoluteString
    }

    static func url(for query: CommunitySkipMarkerQuery) -> URL? {
        guard let imdb = query.normalizedIMDbID else { return nil }
        if !query.isMovie, let order = query.episodeOrdering, order != .aired {
            // IntroDB has no order-conversion API. Let TheIntroDB resolve these.
            return nil
        }
        var components = URLComponents(
            url: baseURL.appendingPathComponent("segments"),
            resolvingAgainstBaseURL: false
        )
        var items = [URLQueryItem(name: "imdb_id", value: imdb)]
        if query.isMovie {
            items.append(URLQueryItem(name: "is_movie", value: "true"))
        } else {
            guard let season = query.season, let episode = query.episode else { return nil }
            items.append(URLQueryItem(name: "season", value: String(season)))
            items.append(URLQueryItem(name: "episode", value: String(episode)))
        }
        components?.queryItems = items
        return components?.url
    }

    static func segments(
        for query: CommunitySkipMarkerQuery,
        session: URLSession = MetadataHTTP.session
    ) async -> [MediaSegment] {
        guard let key = requestKey(for: query), let url = url(for: query) else { return [] }
        return await FlightBoard.shared.load(key: key) {
            guard !Task.isCancelled else { throw CancellationError() }
            let result = await MetadataHTTP.getWithStatus(
                Response.self, url: url, session: session
            )
            guard !Task.isCancelled else { throw CancellationError() }
            guard let response = result.value else { return [] }
            return segments(from: response, duration: query.duration)
        }
    }

    /// Cancels every in-flight IntroDB lookup except `keeping` (the incoming
    /// item's request key). Outgoing player teardown must pass the next item's
    /// key — or call ``cancelInFlight(keys:)`` for only the closing item — so a
    /// play-next handoff never aborts the replacement episode's fetch.
    static func cancelInFlight(keeping key: String?) async {
        await FlightBoard.shared.cancelInFlight(keeping: key)
    }

    /// Cancels only the listed keys (the player that is closing).
    static func cancelInFlight(keys: Set<String>) async {
        await FlightBoard.shared.cancelInFlight(keys: keys)
    }

    /// Test seam: drop every in-flight entry without recording a cacheable miss.
    static func resetInFlightForTesting() async {
        await FlightBoard.shared.reset()
    }

    static func segments(from response: Response, duration: TimeInterval? = nil) -> [MediaSegment] {
        let pairs: [(MediaSegment.Kind, Response.Segment?)] = [
            (.intro, response.intro), (.recap, response.recap), (.credits, response.outro)
        ]
        let resolvedDuration = duration.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let segments = pairs.compactMap { kind, segment -> MediaSegment? in
            guard let segment else { return nil }
            return mediaSegment(
                id: "introdb-\(kind.rawValue)",
                kind: kind,
                wire: segment,
                duration: resolvedDuration
            )
        }
        let postCredits = response.post_credits.flatMap { wire in
            mediaSegment(
                id: "introdb-post-credits",
                kind: .postCredits,
                wire: wire,
                duration: resolvedDuration
            )
        }
        var normalized = segments.normalizedSkipMarkers(
            duration: resolvedDuration, protecting: postCredits
        )
        if let postCredits {
            normalized.append(postCredits)
            normalized = normalized.normalizedSkipMarkers(duration: resolvedDuration)
        }
        return normalized
    }

    /// Open start → `0`; open end → `duration` when known. A still-open end with
    /// no duration is dropped (no skip target). Zero-span results are left for
    /// ``normalizedSkipMarkers`` to filter.
    private static func mediaSegment(
        id: String,
        kind: MediaSegment.Kind,
        wire: Response.Segment,
        duration: TimeInterval?
    ) -> MediaSegment? {
        let startMS = wire.startMilliseconds
        let endMS = wire.endMilliseconds
        guard startMS != nil || endMS != nil else { return nil }
        let start = (startMS ?? 0) / 1000
        let end: TimeInterval
        if let endMS {
            end = endMS / 1000
        } else if let duration {
            end = duration
        } else {
            return nil
        }
        guard start.isFinite, end.isFinite, start >= 0 else { return nil }
        return MediaSegment(id: id, kind: kind, start: start, end: end)
    }
}

// MARK: - In-flight board

extension IntroDBClient {
    /// Coalesces concurrent lookups per URL key. A cancelled wait never caches an
    /// empty miss and never completes a different caller's request as "no markers".
    actor FlightBoard {
        static let shared = FlightBoard()

        private struct Entry {
            let task: Task<Result<[MediaSegment], CancellationError>, Never>
        }

        private var inFlight: [String: Entry] = [:]

        func load(
            key: String,
            operation: @escaping @Sendable () async throws -> [MediaSegment]
        ) async -> [MediaSegment] {
            if let existing = inFlight[key] {
                // Join the in-flight lookup. A cancelled flight yields [] to every
                // waiter and is never treated as a cacheable empty miss — a later
                // caller starts a fresh request once the slot is clear.
                return await settle(existing.task)
            }

            let task = Task<Result<[MediaSegment], CancellationError>, Never> {
                do {
                    return .success(try await operation())
                } catch is CancellationError {
                    return .failure(CancellationError())
                } catch {
                    return .success([])
                }
            }
            inFlight[key] = Entry(task: task)
            let result = await settle(task)
            if inFlight[key]?.task == task {
                inFlight[key] = nil
            }
            return result
        }

        private func settle(
            _ task: Task<Result<[MediaSegment], CancellationError>, Never>
        ) async -> [MediaSegment] {
            let result = await task.value
            if Task.isCancelled { return [] }
            switch result {
            case .success(let segments):
                return segments
            case .failure:
                // Cancellation is not a negative cache entry.
                return []
            }
        }

        func cancelInFlight(keeping key: String?) {
            for (flightKey, entry) in inFlight {
                guard flightKey != key else { continue }
                entry.task.cancel()
                inFlight[flightKey] = nil
            }
        }

        func cancelInFlight(keys: Set<String>) {
            for key in keys {
                guard let entry = inFlight.removeValue(forKey: key) else { continue }
                entry.task.cancel()
            }
        }

        func reset() {
            for (_, entry) in inFlight { entry.task.cancel() }
            inFlight.removeAll()
        }
    }
}
