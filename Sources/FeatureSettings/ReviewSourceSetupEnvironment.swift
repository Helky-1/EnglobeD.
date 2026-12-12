import SwiftUI

private struct ReviewSourceSetupActionKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

public extension EnvironmentValues {
    /// Asks the app shell to present the Englobed post–Stremio source setup again.
    var reviewSourceSetup: () -> Void {
        get { self[ReviewSourceSetupActionKey.self] }
        set { self[ReviewSourceSetupActionKey.self] = newValue }
    }
}
