import XCTest
@testable import StremioKit

final class CacheTests: XCTestCase {
    /// Mutable clock for TTL tests; `@unchecked Sendable` keeps the `@Sendable`
    /// AddonCache clock closure valid under complete concurrency checking.
    private final class TestClock: @unchecked Sendable {
        var now: Date
        init(_ now: Date) { self.now = now }
    }

    func testTTLExpiry() async {
        let clock = TestClock(Date(timeIntervalSince1970: 1_000))
        let cache = AddonCache(capacity: 8, clock: { clock.now })
        let url = URL(string: "https://addon.example/manifest.json")!
        let data = Data("manifest".utf8)
        await cache.store(data, for: url, kind: .manifest)
        let hit = await cache.value(for: url, kind: .manifest)
        XCTAssertEqual(hit, data)

        clock.now = clock.now.addingTimeInterval(AddonCache.manifestTTL + 1)
        let missed = await cache.value(for: url, kind: .manifest)
        XCTAssertNil(missed)
    }

    func testStreamsNeverCached() async {
        let cache = AddonCache()
        let url = URL(string: "https://addon.example/stream/movie/tt1.json")!
        await cache.store(Data("streams".utf8), for: url, kind: .stream)
        let streamValue = await cache.value(for: url, kind: .stream)
        let count = await cache.count()
        XCTAssertNil(streamValue)
        XCTAssertEqual(count, 0)
    }

    func testLRUEviction() async {
        let cache = AddonCache(capacity: 2)
        let u1 = URL(string: "https://a.example/1")!
        let u2 = URL(string: "https://a.example/2")!
        let u3 = URL(string: "https://a.example/3")!
        await cache.store(Data("1".utf8), for: u1, kind: .catalog)
        await cache.store(Data("2".utf8), for: u2, kind: .catalog)
        _ = await cache.value(for: u1, kind: .catalog) // touch u1 → u2 is oldest
        await cache.store(Data("3".utf8), for: u3, kind: .catalog)
        let count = await cache.count()
        let v1 = await cache.value(for: u1, kind: .catalog)
        let v2 = await cache.value(for: u2, kind: .catalog)
        let v3 = await cache.value(for: u3, kind: .catalog)
        XCTAssertEqual(count, 2)
        XCTAssertNotNil(v1)
        XCTAssertNil(v2)
        XCTAssertNotNil(v3)
    }

    func testInvalidateByAddonPrefix() async {
        let cache = AddonCache()
        let base = URL(string: "https://addon.example")!
        let addonManifest = URL(string: "https://addon.example/manifest.json")!
        let otherManifest = URL(string: "https://other.example/manifest.json")!
        await cache.store(Data("m".utf8), for: addonManifest, kind: .manifest)
        await cache.store(Data("c".utf8), for: URL(string: "https://addon.example/catalog/movie/top.json")!, kind: .catalog)
        await cache.store(Data("o".utf8), for: otherManifest, kind: .manifest)
        await cache.invalidate(addonBaseURL: base)
        let addonValue = await cache.value(for: addonManifest, kind: .manifest)
        let otherValue = await cache.value(for: otherManifest, kind: .manifest)
        XCTAssertNil(addonValue)
        XCTAssertNotNil(otherValue)
    }
}
