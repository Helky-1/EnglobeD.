import StremioKit
import XCTest
@testable import ProviderStremio

final class StremioAddonPreferencesTests: XCTestCase {
    func testMergedKeepsLocalOrderAndDisablesConfigurationRequired() throws {
        let configurable = try descriptor(
            url: "https://a.example/manifest.json",
            name: "NeedsConfig",
            configurationRequired: true
        )
        let ready = try descriptor(
            url: "https://b.example/manifest.json",
            name: "Ready",
            configurationRequired: false
        )
        let saved = StremioAddonPreferences(ordered: [
            .init(transportURL: ready.transportUrl, isEnabled: true),
            .init(transportURL: configurable.transportUrl, isEnabled: true),
        ])
        let merged = StremioAddonPreferences.merged(
            saved: saved,
            descriptors: [configurable, ready]
        )
        XCTAssertEqual(merged.ordered.map(\.transportURL), [ready.transportUrl, configurable.transportUrl])
        XCTAssertEqual(merged.ordered.map(\.isEnabled), [true, false])
        let sections = merged.sections(for: [configurable, ready])
        XCTAssertEqual(sections.enabled, [ready.transportUrl])
        XCTAssertEqual(sections.disabled, [configurable.transportUrl])
    }

    func testMergedSeedsAvailableWhenNoSavedPrefs() throws {
        let ready = try descriptor(
            url: "https://b.example/manifest.json",
            name: "Ready",
            configurationRequired: false
        )
        let merged = StremioAddonPreferences.merged(saved: nil, descriptors: [ready])
        XCTAssertEqual(merged.ordered.map(\.transportURL), [ready.transportUrl])
        XCTAssertEqual(merged.enabledTransportURLs(from: [ready]), [ready.transportUrl])
    }

    private func descriptor(
        url: String,
        name: String,
        configurationRequired: Bool
    ) throws -> AddonDescriptor {
        let json = """
        {
          "transportUrl":"\(url)",
          "manifest":{
            "id":"\(name.lowercased())",
            "version":"1.0.0",
            "name":"\(name)",
            "resources":["catalog"],
            "types":["movie"],
            "catalogs":[],
            "behaviorHints":{"configurationRequired":\(configurationRequired)}
          }
        }
        """
        return try StremioJSON.decoder.decode(AddonDescriptor.self, from: Data(json.utf8))
    }
}
