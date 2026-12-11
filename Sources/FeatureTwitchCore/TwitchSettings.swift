import CoreModels
import Foundation
import TwitchKit

/// Préférences Twitch persistées par profil (pas de UserDefaults dans les vues).
public struct TwitchSettings: Codable, Equatable, Sendable {
    public var adProtection: TwitchAdProtectionMode
    public var customProxyTemplate: String
    public var defaultQuality: String
    public var chatEnabledByDefault: Bool
    public var audioOnlyByDefault: Bool

    public init(
        adProtection: TwitchAdProtectionMode = .delay,
        customProxyTemplate: String = "",
        defaultQuality: String = TwitchQualityPreference.auto.storageValue,
        chatEnabledByDefault: Bool = false,
        audioOnlyByDefault: Bool = false
    ) {
        self.adProtection = adProtection
        self.customProxyTemplate = customProxyTemplate
        self.defaultQuality = defaultQuality
        self.chatEnabledByDefault = chatEnabledByDefault
        self.audioOnlyByDefault = audioOnlyByDefault
    }

    public static let `default` = TwitchSettings()

    public var qualityPreference: TwitchQualityPreference {
        TwitchQualityPreference.parse(defaultQuality)
    }
}

public protocol TwitchSettingsStoring: Sendable {
    func load() -> TwitchSettings
    func save(_ settings: TwitchSettings)
}

public final class TwitchSettingsStore: TwitchSettingsStoring, @unchecked Sendable {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, namespace: String? = nil) {
        self.defaults = defaults
        self.key = SettingsKey.scoped("com.englobed.twitchSettings", namespace: namespace)
    }

    public func load() -> TwitchSettings {
        guard let data = defaults.data(forKey: key),
              let settings = try? JSONDecoder().decode(TwitchSettings.self, from: data)
        else {
            return .default
        }
        return settings
    }

    public func save(_ settings: TwitchSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: key)
        }
    }
}

@MainActor
@Observable
public final class TwitchSettingsModel {
    public var settings: TwitchSettings {
        didSet { store.save(settings) }
    }

    private let store: TwitchSettingsStoring

    public init(store: TwitchSettingsStoring = TwitchSettingsStore()) {
        self.store = store
        self.settings = store.load()
    }

    public func reload() {
        settings = store.load()
    }
}
