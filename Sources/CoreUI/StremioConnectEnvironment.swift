import SwiftUI

public extension EnvironmentValues {
    /// Opens Stremio account sign-in from Home empty states and related callouts.
    @Entry var onConnectStremioAccount: (@MainActor () -> Void)?
}
