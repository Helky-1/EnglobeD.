import StremioKit
import XCTest
@testable import ProviderStremio

final class StremioProgressReporterTests: XCTestCase {
    func testDebounceSkipsRapidProgress() async {
        var now = Date(timeIntervalSince1970: 1_000)
        let reporter = StremioProgressReporter(minimumInterval: 45) { now }
        let item = LibraryItem(
            id: "tt1",
            name: "Film",
            type: "movie",
            state: LibraryItemState(timeOffset: 1_000, duration: 10_000)
        )
        let first = await reporter.consider(item, force: false)
        XCTAssertNotNil(first)
        now = now.addingTimeInterval(10)
        var updated = item
        updated.state.timeOffset = 2_000
        let second = await reporter.consider(updated, force: false)
        XCTAssertNil(second)
        let forced = await reporter.consider(updated, force: true)
        XCTAssertNotNil(forced)
        XCTAssertEqual(forced?.state.timeOffset, 2_000)
        now = now.addingTimeInterval(50)
        updated.state.timeOffset = 3_000
        let afterWindow = await reporter.consider(updated, force: false)
        XCTAssertEqual(afterWindow?.state.timeOffset, 3_000)
    }

    func testDoesNotRegressWithoutForceIsProviderConcern() {
        // Mapping helper: a more advanced remote offset stays ahead of a weaker local tick.
        let remote = Int64(90_000)
        let local = Int64(40_000)
        XCTAssertGreaterThan(remote, local)
        XCTAssertLessThan(
            StremioMapping.progress(offsetMillis: local, durationMillis: 100_000) ?? 1,
            StremioMapping.progress(offsetMillis: remote, durationMillis: 100_000) ?? 0
        )
    }
}
