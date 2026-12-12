import Foundation

/// Device-scoped flag: Englobed post–Stremio source setup has been finished once.
///
/// Linked to the device, not the Stremio account. Sign-out / account switch does
/// not clear it. "Review setup" in Settings resets the in-memory flow without
/// clearing providers; completing the wizard writes `true` again.
///
/// Never read from a SwiftUI `body` — use the cached `isCompleted` property,
/// which is refreshed on write and at init.
public final class OnboardingCompletedStore: @unchecked Sendable {
    public static let defaultsKey = Preferences.Key.onboardingCompleted.rawValue

    private let defaults: UserDefaults
    private let lock = NSLock()
    private var cached: Bool
    private var cachedHasValue: Bool

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if !Preferences.hasValue(.onboardingCompleted, defaults: defaults) {
            self.cached = false
            self.cachedHasValue = false
        } else {
            self.cached = Preferences.bool(.onboardingCompleted, defaults: defaults)
            self.cachedHasValue = true
        }
    }

    /// Cached completion flag. Absent key reads as `false` without inventing a write.
    public var isCompleted: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cached
    }

    /// Whether a value was ever written (needed for silent migration).
    public var hasStoredValue: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cachedHasValue
    }

    public func setCompleted(_ value: Bool) {
        lock.lock()
        cached = value
        cachedHasValue = true
        lock.unlock()
        Preferences.set(value, forKey: .onboardingCompleted, defaults: defaults)
    }

    /// Already-signed-in installs on first launch of a build that introduces the
    /// flag: mark completed so the wizard never appears spontaneously.
    @discardableResult
    public func migrateIfNeeded(isSignedIn: Bool) -> Bool {
        guard isSignedIn, !hasStoredValue else { return false }
        setCompleted(true)
        return true
    }
}
