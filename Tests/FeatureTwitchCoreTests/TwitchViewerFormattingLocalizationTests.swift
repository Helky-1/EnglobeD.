import XCTest
@testable import FeatureTwitchCore

final class TwitchViewerFormattingLocalizationTests: XCTestCase {
    func testSmallCountsUseLocalizedGrouping() {
        let english = Locale(identifier: "en_US")
        let french = Locale(identifier: "fr_FR")
        XCTAssertEqual(TwitchViewerFormatting.format(999, locale: english), "999")
        // French grouping for values that use NumberFormatter path stays digit-only under 1000.
        XCTAssertEqual(TwitchViewerFormatting.format(42, locale: french), "42")
        XCTAssertTrue(TwitchViewerFormatting.format(1500, locale: english).contains("K"))
        XCTAssertTrue(TwitchViewerFormatting.format(2_500_000, locale: french).contains("M"))
    }
}
