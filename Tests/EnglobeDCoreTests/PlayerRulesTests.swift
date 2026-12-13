import XCTest
@testable import EnglobeDCore

final class PlayerRulesTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "PlayerRulesTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        if let suiteName {
            defaults?.removePersistentDomain(forName: suiteName)
        }
        defaults = nil
        suiteName = nil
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
