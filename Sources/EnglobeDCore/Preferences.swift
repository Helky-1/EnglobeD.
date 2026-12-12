import Foundation

/// Device-scoped preference keys used by Englobed (not profile-scoped).
///
/// Mirrors the historical `Preferences.Key` shape expected by Englobed prompts.
/// Values are never read from a SwiftUI `body` — use the cached store APIs.
public enum Preferences: Sendable {
    public enum Key: String, Sendable {
        case onboardingCompleted = "com.englobed.onboardingCompleted"
    }

    /// Reads a bool key. Absent keys return `false` without writing.
    public static func bool(_ key: Key, defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: key.rawValue)
    }

    public static func set(_ value: Bool, forKey key: Key, defaults: UserDefaults = .standard) {
        defaults.set(value, forKey: key.rawValue)
    }

    public static func hasValue(_ key: Key, defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: key.rawValue) != nil
    }
}
