import CoreModels
import CoreUI
import SwiftUI

public struct StremioAccountSettingsView: View {
    let account: Account
    let authKey: String
    let sessionExpired: Bool
    @Bindable var playback: PlaybackSettingsModel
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
        self._playback = Bindable(wrappedValue: playback)
        self.onReconnect = onReconnect
        self.onSignOut = onSignOut
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if sessionExpired {
                SessionExpiredBanner(onReconnect: onReconnect)
                    .tvOSFocusSection()
            }
            SettingsPanel(title: "Account") {
                VStack(alignment: .leading, spacing: 12) {
                    LabeledContent("Email") {
                        Text(verbatim: account.userName)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    NavigationLink {
                        StremioAddonsSettingsView(accountID: account.id, authKey: authKey)
                    } label: {
                        Label("Addons", systemImage: "puzzlepiece.extension")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(SettingsFormButtonStyle())
                    .accessibilityIdentifier("stremio-account-addons-link")
                    Button(role: .destructive, action: onSignOut) {
                        Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(SettingsFormButtonStyle())
                    .accessibilityIdentifier("stremio-account-sign-out")
                }
            }
            StremioStreamSelectionSettings(selectionMode: $playback.settings.versionSelectionMode)
                .tvOSFocusSection()
        }
    }
}