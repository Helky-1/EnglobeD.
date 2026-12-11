import XCTest

/// Mirrors `scripts/check-localization.sh` policy for unit-test visibility.
final class EnglobedLocalizationPolicyTests: XCTestCase {
    func testAllowedLanguagesAreOnlyEnglishAndFrench() {
        XCTAssertEqual(EnglobedLocalizationPolicy.allowedLanguages, ["en", "fr"])
    }

    func testRejectsUnexpectedLanguage() {
        XCTAssertFalse(
            EnglobedLocalizationPolicy.isValid(localizations: ["en": "Hi", "de": "Hallo"])
        )
    }

    func testRequiresBothWhenAnyLocalizationPresent() {
        XCTAssertFalse(EnglobedLocalizationPolicy.isValid(localizations: ["en": "Hi"]))
        XCTAssertFalse(EnglobedLocalizationPolicy.isValid(localizations: ["fr": "Salut"]))
        XCTAssertTrue(EnglobedLocalizationPolicy.isValid(localizations: ["en": "Hi", "fr": "Salut"]))
        XCTAssertTrue(EnglobedLocalizationPolicy.isValid(localizations: [:]))
    }
}

enum EnglobedLocalizationPolicy {
    static let allowedLanguages: Set<String> = ["en", "fr"]

    static func isValid(localizations: [String: String]) -> Bool {
        guard !localizations.isEmpty else { return true }
        let keys = Set(localizations.keys)
        guard keys.isSubset(of: allowedLanguages) else { return false }
        return keys.contains("en") && keys.contains("fr")
    }
}
