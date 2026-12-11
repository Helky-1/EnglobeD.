#if canImport(SwiftUI)
import SwiftUI

/// Whether Seerr/Jellyseerr is connected for the active profile, injected at the
/// app root (`RootView` / `EnglobedRootView`) alongside `\.plozzCardStyle` and
/// `\.plozzWatchStatusIndicator`.
///
/// Defaults to `false`. Seerr integration is removed in this build; the environment
/// key remains so card corner marks compile without threading a `Bool` through
/// every shelf and grid.
private struct PlozzSeerConnectedKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

public extension EnvironmentValues {
    var plozzSeerConnected: Bool {
        get { self[PlozzSeerConnectedKey.self] }
        set { self[PlozzSeerConnectedKey.self] = newValue }
    }
}
#endif