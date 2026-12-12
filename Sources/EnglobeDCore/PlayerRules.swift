import Foundation

/// Cached playback rules read from ``Preferences`` — never from a SwiftUI `body`.
///
/// Views and player shells consume these values after load / settings commit so
/// preference I/O stays outside view rendering.
public enum PlayerRules: Sendable {
    /// Allowed "Skip button on-screen" durations, in seconds.
    public static let skipOfferSecondOptions: [Int] = [5, 10, 15, 20]

    /// Default offer window when the preference is absent or out of range.
    public static let defaultSkipOfferSeconds: Int = 10

    /// How long the manual Skip button stays on screen before it dismisses
    /// without skipping. Never triggers an auto-skip of the intro.
    public static func skipOfferSeconds(defaults: UserDefaults = .standard) -> Int {
        let raw = Preferences.integer(.skipOfferSeconds, defaults: defaults)
        guard Self.skipOfferSecondOptions.contains(raw) else {
            return Self.defaultSkipOfferSeconds
        }
        return raw
    }

    public static func setSkipOfferSeconds(_ seconds: Int, defaults: UserDefaults = .standard) {
        let value = Self.skipOfferSecondOptions.contains(seconds)
            ? seconds : Self.defaultSkipOfferSeconds
        Preferences.set(value, forKey: .skipOfferSeconds, defaults: defaults)
    }
}

/// Thin facade kept for call sites that historically looked up
/// `IntroDBSkipLogic.offerTimeoutSeconds` (hard-coded 10).
public enum IntroDBSkipLogic: Sendable {
    /// Playback-tied offer window for the Skip button (manual / ask mode).
    public static func offerTimeoutSeconds(defaults: UserDefaults = .standard) -> TimeInterval {
        TimeInterval(PlayerRules.skipOfferSeconds(defaults: defaults))
    }
}
