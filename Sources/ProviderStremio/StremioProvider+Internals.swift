import CoreModels
import Foundation
import StremioKit

extension StremioProvider {
    func authKey() throws -> String {
        let token = session.accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { throw AppError.unauthorized }
        return token
    }

    func loadAddons(force: Bool) async throws -> [AddonDescriptor] {
        if !force, let cached = await addonsCache.get() { return cached }
        do {
            let addons = try await api.addonCollectionGet(authKey: try authKey(), update: true)
            await addonsCache.set(addons)
            return addons
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    func enabledAddons() async throws -> [AddonDescriptor] {
        let addons = try await loadAddons(force: false)
        let prefs = StremioAddonPreferences.merged(
            saved: preferenceStore.load(accountID: accountID, profileID: profileID),
            descriptors: addons
        )
        let enabled = Set(prefs.enabledTransportURLs(from: addons))
        return prefs.ordered.compactMap { entry in
            guard enabled.contains(entry.transportURL),
                  let addon = addons.first(where: { $0.transportUrl == entry.transportURL }),
                  !addon.manifest.behaviorHints.configurationRequired else { return nil }
            return addon
        }
    }

    func libraryItems(force: Bool) async throws -> [LibraryItem] {
        if !force, let cached = await libraryCache.get() { return cached }
        do {
            let items = try await api.libraryItems(authKey: try authKey())
            await libraryCache.set(items)
            return items
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    func putLibrary(_ items: [LibraryItem]) async throws {
        do {
            try await api.putLibraryItems(authKey: try authKey(), items)
            var current = (try? await libraryItems(force: false)) ?? []
            for item in items {
                if let index = current.firstIndex(where: { $0.id == item.id }) {
                    current[index] = item
                } else {
                    current.append(item)
                }
            }
            await libraryCache.set(current)
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    func metaDetail(for id: String) async throws -> MetaDetail {
        if let cached = await metaCache.get()?[id] { return cached }
        let addons = try await enabledAddons()
        await aggregator.updateAddons(addons)
        let typeOrder: [String] = id.contains(":")
            ? ["series", "movie", "channel"]
            : ["movie", "series", "channel"]
        for type in typeOrder {
            if let detail = await aggregator.meta(type: type, id: id) {
                var map = await metaCache.get() ?? [:]
                map[id] = detail
                await metaCache.set(map)
                await StremioMetaImageCache.shared.store(detail)
                return detail
            }
        }
        throw AppError.notFound
    }

    func metaCacheSync(_ id: String) -> MetaDetail? {
        StremioMetaImageCache.shared.detail(for: id)
    }

    func catalogPage(
        _ catalog: StremioCatalogID, startIndex: Int, limit: Int
    ) async throws -> HomeRowPage {
        let client = AddonClient(transportURL: catalog.transportURL, transport: transport)
        let extra: [String: String] = startIndex > 0 ? ["skip": String(startIndex)] : [:]
        do {
            let metas = try await client.catalog(type: catalog.type, id: catalog.catalogID, extra: extra)
            let pageMetas = Array(metas.prefix(limit))
            let items = pageMetas.map {
                StremioMapping.item(from: $0, libraryID: catalog.rawValue, accountID: accountID)
            }
            let exhausted = metas.isEmpty || metas.count < limit || pageMetas.count < limit
            let next = exhausted ? nil : startIndex + items.count
            return HomeRowPage(
                items: items,
                nextOffset: next,
                totalCountHint: next == nil ? startIndex + items.count : nil
            )
        } catch {
            throw StremioErrorMapping.appError(from: error)
        }
    }

    func cachedStreams(type: String, id: String) async throws -> AggregatedStreams {
        if let cached = await streamCache.read(id) { return cached }
        return try await resolveStreams(type: type, id: id)
    }

    func resolveStreams(type: String, id: String) async throws -> AggregatedStreams {
        let addons = try await enabledAddons()
        await aggregator.updateAddons(addons)
        let aggregated = await streams.resolve(type: type, id: id)
        await streamCache.write(id, aggregated)
        return aggregated
    }

    func addonSubtitleTracks(
        for itemID: String,
        type: String,
        hints: StreamBehaviorHints,
        startingID: Int
    ) async throws -> [MediaTrack] {
        let addons = try await enabledAddons()
        await aggregator.updateAddons(addons)
        var extra: [String: String] = [:]
        if let hash = hints.videoHash { extra["videoHash"] = hash }
        if let size = hints.videoSize { extra["videoSize"] = String(size) }
        if let filename = hints.filename { extra["filename"] = filename }
        let aggregated = await aggregator.subtitles(type: type, id: itemID, extra: extra)
        if aggregated.items.isEmpty, let imdb = StremioMapping.imdbID(from: itemID), imdb != itemID {
            let fallback = await aggregator.subtitles(type: type, id: imdb, extra: extra)
            return StremioMapping.subtitleTracks(from: fallback.items, startingID: startingID)
        }
        return StremioMapping.subtitleTracks(from: aggregated.items, startingID: startingID)
    }

    func nextEpisode(after entry: LibraryItem) async throws -> MediaItem? {
        guard let videoID = entry.state.videoId else { return nil }
        let detail = try await metaDetail(for: entry.id)
        let ordered = detail.videos.sorted {
            ($0.season ?? 0, $0.episode ?? 0) < ($1.season ?? 0, $1.episode ?? 0)
        }
        guard let index = ordered.firstIndex(where: { $0.id == videoID }),
              index + 1 < ordered.count else { return nil }
        let next = ordered[index + 1]
        let media = StremioMapping.episodeItem(
            from: next,
            seriesID: detail.id,
            seriesTitle: detail.name,
            accountID: accountID
        )
        guard media.locallyValidatedPlayableSource else { return nil }
        return media
    }
}

actor StremioCacheBox<Value: Sendable> {
    private var value: Value?

    func get() -> Value? { value }
    func set(_ value: Value?) { self.value = value }
}

actor StremioStreamCache {
    private var values: [String: AggregatedStreams] = [:]

    func read(_ id: String) -> AggregatedStreams? { values[id] }
    func write(_ id: String, _ streams: AggregatedStreams) { values[id] = streams }
}

/// Synchronous snapshot for `imageURL(itemID:kind:)` (MediaProvider is sync).
final class StremioMetaImageCache: @unchecked Sendable {
    static let shared = StremioMetaImageCache()
    private let lock = NSLock()
    private var values: [String: MetaDetail] = [:]

    func store(_ detail: MetaDetail) {
        lock.lock(); defer { lock.unlock() }
        values[detail.id] = detail
    }

    func detail(for id: String) -> MetaDetail? {
        lock.lock(); defer { lock.unlock() }
        return values[id]
    }
}
