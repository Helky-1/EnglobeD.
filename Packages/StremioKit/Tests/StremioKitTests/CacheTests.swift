import XCTest
@testable import StremioKit

final class CacheTests: XCTestCase {
    func testTTLExpiry() async {
        var now = Date(timeIntervalSince1970: 1_000)
        let cache = AddonCache(capacity: 8, clock: { now })
        let url = URL(string: "https://addon.example/manifest.json")!
        let data = Data("manifest".utf8)
        await cache.store(data, for: url, kind: .manifest)
        let hit = await cache.value(for: url, kind: .manifest)
        XCTAssertEqual(hit, data)

        now = now.addingTimeInterval(AddonCache.manifestTTL + 1)
        let missed = await cache.value(for: url, kind: .manifest)
        XCTAssertNil(missed)
    }

    func testStreamsNeverCached() async {
        let cache = AddonCache()
        let url = URL(string: "https://addon.example/stream/movie/tt1.json")!
        await cache.store(Data("streams".utf8), for: url, kind: .stream)
        XCTAssertNil(await cache.value(for: url, kind: .stream))
        XCTAssertEqual(await cache.count(), 0)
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
        XCTAssertEqual(await cache.count(), 2)
        XCTAssertNotNil(await cache.value(for: u1, kind: .catalog))
        XCTAssertNil(await cache.value(for: u2, kind: .catalog))
        XCTAssertNotNil(await cache.value(for: u3, kind: .catalog))
    }

    func testInvalidateByAddonPrefix() async {
        let cache = AddonCache()
        let base = URL(string: "https://addon.example")!
        await cache.store(Data("m".utf8), for: URL(string: "https://addon.example/manifest.json")!, kind: .manifest)
        await cache.store(Data("c".utf8), for: URL(string: "https://addon.example/catalog/movie/top.json")!, kind: .catalog)
        await cache.store(Data("o".utf8), for: URL(string: "https://other.example/manifest.json")!, kind: .manifest)
        await cache.invalidate(addonBaseURL: base)
        XCTAssertNil(await cache.value(for: URL(string: "https://addon.example/manifest.json")!, kind: .manifest))
        XCTAssertNotNil(await cache.value(for: URL(string: "https://other.example/manifest.json")!, kind: .manifest))
    }
}
