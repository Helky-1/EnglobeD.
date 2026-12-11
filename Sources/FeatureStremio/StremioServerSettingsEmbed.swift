import CoreModels
import CoreUI
import SwiftUI

/// Settings → Servers → Stremio account embed.
public struct StremioServerSettingsEmbed: View {
    let account: Account
    let authKey: String
    let sessionExpired: Bool
    let playback: PlaybackSettingsModel
    let onReconnect: () -> Void
    let onSignOut: () -> Void

    public init(
        account: Account,
        authKey: String,
        sessionExpired: Bool,
        playback: PlaybackSettingsModel,
        onReconnect: @escaping () -> Void,
        onSignOut: @escaping () -> Void
    ) {
        self.account = account
        self.authKey = authKey
        self.sessionExpired = sessionExpired
        self.playback = playback
        self.onReconnect = onReconnect
        self.onSignOut = onSignOut
    }

    public var body: some View {
        SettingsPanel(title: "Stremio") {
            StremioAccountSettingsView(
                account: account,
                authKey: authKey,
                sessionExpired: sessionExpired,
                playback: playback,
                onReconnect: onReconnect,
                onSignOut: onSignOut
            )
        }
    }
}