import XCTest
@testable import FeatureSettings

final class SettingsHelpCatalogTests: XCTestCase {
    func testUseIntroDBHelpIsPresentAndNonEmpty() {
        let entry = SettingsHelpCatalog.entry(for: .useIntroDB)
        XCTAssertEqual(entry.id, .useIntroDB)
        XCTAssertEqual(SettingsHelpCatalog.allEntries.map(\.id), LocalizedHelp.allCases)
        // LocalizedStringResource equality is unavailable; resolve via String(localized:).
        XCTAssertFalse(String(localized: entry.title).isEmpty)
        XCTAssertFalse(String(localized: entry.body).isEmpty)
        XCTAssertTrue(String(localized: entry.body).localizedCaseInsensitiveContains("IntroDB"))
    }
}
