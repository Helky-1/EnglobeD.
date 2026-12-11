import CoreModels
import Foundation
import StremioKit

/// Profile-local enablement and ordering for a Stremio account's addons.
///
/// Preferences are stored on-device only; they are not written back to the Stremio account.
public struct StremioAddonPreferences: Codable, Sendable, Equatable {
    public struct Entry: Codable, Sendable, Equatable, Hashable, Identifiable {
        public var transportURL: String
        public var isEnabled: Bool
        public var id: String { transportURL }

        public init(transportURL: String, isEnabled: Bool) {
            self.transportURL = transportURL
            self.isEnabled = isEnabled
        }
    }

    public var ordered: [Entry]

    public init(ordered: [Entry] = []) {
        self.ordered = ordered
    }

    public func sections(
        for descriptors: [AddonDescriptor]
    ) -> OrderedVisibilityList.Sections<String> {
        let byURL = Dictionary(uniqueKeysWithValues: descriptors.map { ($0.transportUrl, $0) })
        let available = descriptors.map(\.transportUrl)
        var enabled: [String] = []
        var disabled: [String] = []
        var seen: Set<String> = []
        for entry in ordered where byURL[entry.transportURL] != nil {
            seen.insert(entry.transportURL)
            if entry.isEnabled, !(byURL[entry.transportURL]?.manifest.behaviorHints.configurationRequired ?? false) {
                enabled.append(entry.transportURL)
            } else {
                disabled.append(entry.transportURL)
            }
        }
        for url in available where !seen.contains(url) {
            let descriptor = byURL[url]
            if descriptor?.manifest.behaviorHints.configurationRequired == true {
                disabled.append(url)
            } else {
                enabled.append(url)
            }
        }
        return .init(enabled: enabled, disabled: disabled)
    }

    public static func merged(
        saved: StremioAddonPreferences?,
        descriptors: [AddonDescriptor]
    ) -> StremioAddonPreferences {
        let available = descriptors.map(\.transportUrl)
        let savedOrder = saved?.ordered.map(\.transportURL) ?? []
        let seed = savedOrder.isEmpty ? available : savedOrder
        let edited = seed + available.filter { !seed.contains($0) }
        let order = OrderedVisibilityList.mergingOrder(edited, into: seed, available: available)
        let savedEnabled = Dictionary(uniqueKeysWithValues: saved?.ordered.map { ($0.transportURL, $0.isEnabled) } ?? [])
        let entries = order.map { url in
            let configurationRequired = descriptors.first { $0.transportUrl == url }?
                .manifest.behaviorHints.configurationRequired ?? false
            let isEnabled = configurationRequired ? false : (savedEnabled[url] ?? true)
            return Entry(transportURL: url, isEnabled: isEnabled)
        }
        return StremioAddonPreferences(ordered: entries)
    }

    public init(sections: OrderedVisibilityList.Sections<String>) {
        ordered = sections.enabled.map { Entry(transportURL: $0, isEnabled: true) }
            + sections.disabled.map { Entry(transportURL: $0, isEnabled: false) }
    }

    public func enabledTransportURLs(from descriptors: [AddonDescriptor]) -> [String] {
        sections(for: descriptors).enabled
    }
}

public struct StremioAddonPreferenceStore: Sendable {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(accountID: String, profileID: String?) -> String {
        if let profileID, !profileID.isEmpty {
            return "stremio.addonPreferences.\(profileID).\(accountID)"
        }
        return "stremio.addonPreferences.\(accountID)"
    }

    public func load(accountID: String, profileID: String? = nil) -> StremioAddonPreferences? {
        guard let data = defaults.data(forKey: key(accountID: accountID, profileID: profileID)) else { return nil }
        return try? JSONDecoder().decode(StremioAddonPreferences.self, from: data)
    }

    public func save(_ preferences: StremioAddonPreferences, accountID: String, profileID: String? = nil) {
        guard let data = try? JSONEncoder().encode(preferences) else { return }
        defaults.set(data, forKey: key(accountID: accountID, profileID: profileID))
    }
}
