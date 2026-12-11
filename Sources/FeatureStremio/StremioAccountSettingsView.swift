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
            SettingsPanel(title: Self.accountTitle) {
                VStack(alignment: .leading, spacing: 12) {
                    LabeledContent(Self.emailLabel) {
                        Text(verbatim: account.userName)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    NavigationLink {
                        StremioAddonsSettingsView(accountID: account.id, authKey: authKey)
                    } label: {
                        Label(Self.addonsLabel, systemImage: "puzzlepiece.extension")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(SettingsFormButtonStyle())
                    .accessibilityIdentifier("stremio-account-addons-link")
                    Button(role: .destructive, action: onSignOut) {
                        Label(Self.signOutLabel, systemImage: "rectangle.portrait.and.arrow.right")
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

    private static let accountTitle = LocalizedStringResource(
        "stremio.account.title",
        defaultValue: "Account",
        comment: "Stremio settings panel title for the signed-in account."
    )
    private static let emailLabel = LocalizedStringResource(
        "stremio.account.email",
        defaultValue: "Email",
        comment: "Label for the Stremio account email row."
    )
    private static let addonsLabel = LocalizedStringResource(
        "stremio.account.addons",
        defaultValue: "Addons",
        comment: "Navigation link from Stremio account settings to the addons list."
    )
    private static let signOutLabel = LocalizedStringResource(
        "stremio.account.signOut",
        defaultValue: "Sign Out",
        comment: "Destructive button that signs out of Stremio."
    )
}
