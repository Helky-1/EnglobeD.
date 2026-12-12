import CoreModels
import XCTest
@testable import FeatureSettings

@MainActor
final class SettingsLibrarySummaryTests: XCTestCase {
    func testStripShowsTheViewersSourceNamesEvenWhenServersShareAHost() {
        let accounts = [
            account("plex-owner", name: "Family Plex", provider: .stremio, url: "https://plex.example"),
            account("plex-viewer", name: "Family Plex", provider: .stremio, url: "https://plex.example"),
            account("jellyfin", name: "Cinema Server", provider: .iptv, url: "https://jellyfin.example:8443"),
            account("jellyfin-2", name: "Harbor", provider: .iptv, url: "https://jellyfin.example:9443"),
            account("excluded", name: "Another profile's server", provider: .twitch, url: "https://silo.example")
        ]
        let included: Set<String> = ["plex-viewer", "jellyfin", "jellyfin-2"]
        let groups = SettingsLibrariesRow.watchedServerGroups(in: accounts) { included.contains($0) }
        XCTAssertEqual(groups.map(\.serverName), ["Family Plex", "Cinema Server", "Harbor"])
        XCTAssertEqual(groups.map(\.providerKind), [.iptv, .iptv, .iptv])
        XCTAssertEqual(SettingsLibrariesRow.watchedServerGroups(in: accounts) { $0 == "excluded" }
            .map(\.serverName), ["Another profile's server"])
        XCTAssertTrue(SettingsLibrariesRow.watchedServerGroups(in: accounts) { _ in false }.isEmpty)
        XCTAssertTrue(SettingsLibrariesRow.watchedServerGroups(in: []) { _ in true }.isEmpty)
    }

    func testStripPreservesDistinctSharesAndTheirTransportIcons() {
        let accounts = [
            account("smb", name: "NAS", provider: .mediaShare, url: "smb://nas.example/Media"),
            account("dav", name: "NAS", provider: .mediaShare, url: "https://nas.example/Media")
        ]
        let groups = SettingsLibrariesRow.watchedServerGroups(in: accounts) { _ in true }
        XCTAssertEqual(groups.map(\.serverName), ["NAS", "NAS"])
        XCTAssertEqual(groups.map(\.transportKind), [.smb, .webDAV])
        XCTAssertNotEqual(groups[0].serverKey, groups[1].serverKey)
    }

    private func account(_ id: String, name: String, provider: ProviderKind, url: String) -> Account {
        Account(
            id: id, server: MediaServer(id: id, name: name, baseURL: URL(string: url)!, provider: provider),
            userID: id, userName: id, deviceID: "test"
        )
    }
}
