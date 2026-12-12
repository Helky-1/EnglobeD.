import XCTest
@testable import EnglobeDCore

final class PlayerRulesTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "PlayerRulesTests.\(UUID().uuidString)")
    }

    override func tearDown() {
        if let suite = defaults?.suiteName {
            defaults.removePersistentDomain(forName: suite)
        }
        defaults = nil
        super.tearDown()
    }

    func testDefaultSkipOfferSecondsIsTen() {
        XCTAssertFalse(Preferences.hasValue(.skipOfferSeconds, defaults: defaults))
        XCTAssertEqual(PlayerRules.skipOfferSeconds(defaults: defaults), 10)
        XCTAssertEqual(IntroDBSkipLogic.offerTimeoutSeconds(defaults: defaults), 10)
    }

    func testSkipOfferSecondsAcceptsAllowedValuesOnly() {
        for seconds in PlayerRules.skipOfferSecondOptions {
            PlayerRules.setSkipOfferSeconds(seconds, defaults: defaults)
            XCTAssertEqual(PlayerRules.skipOfferSeconds(defaults: defaults), seconds)
            XCTAssertEqual(IntroDBSkipLogic.offerTimeoutSeconds(defaults: defaults), TimeInterval(seconds))
        }
        PlayerRules.setSkipOfferSeconds(7, defaults: defaults)
        XCTAssertEqual(PlayerRules.skipOfferSeconds(defaults: defaults), 10)
        Preferences.set(99, forKey: .skipOfferSeconds, defaults: defaults)
        XCTAssertEqual(PlayerRules.skipOfferSeconds(defaults: defaults), 10)
    }
}
