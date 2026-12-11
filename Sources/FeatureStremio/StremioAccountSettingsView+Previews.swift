#if DEBUG
import CoreModels
import CoreUI
import FeatureStremioCore
import StremioKit
import SwiftUI

#Preview("Stremio account") {
    StremioAccountSettingsView(
        account: Account(
            id: "acc",
            server: MediaServer(
                id: "s",
                name: "Stremio",
                baseURL: URL(string: "https://api.strem.io/")!,
                provider: .stremio
            ),
            userID: "u",
            userName: "preview@example.com",
            deviceID: "device"
        ),
        authKey: "preview",
        sessionExpired: false,
        playback: PlaybackSettingsModel(),
        onReconnect: {},
        onSignOut: {}
    )
    .padding()
}

#Preview("Stremio addons") {
    StremioAddonsSettingsView(
        model: StremioAddonsSettingsViewModel(
            accountID: "acc",
            authKey: "preview",
            fetchAddons: { _, _ in
                [
                    AddonDescriptor(
                        transportUrl: "https://v3-cinemeta.strem.io/manifest.json",
                        manifest: AddonManifest(
                            id: "com.linvo.cinemeta",
                            name: "Cinemeta",
                            version: "3.0.13",
                            resources: [.name("catalog"), .name("meta")],
                            types: ["movie", "series"],
                            catalogs: [
                                CatalogDefinition(type: "movie", id: "top", name: "Top Movies")
                            ]
                        )
                    )
                ]
            }
        )
    )
}

#Preview("Stremio stream selection") {
    StremioStreamSelectionSettings(
        selectionMode: .constant(.askEveryTime)
    )
    .padding()
}

#Preview("Stremio sign-in") {
    StremioSignInView(
        model: StremioAuthViewModel(
            deviceID: "preview",
            signIn: { _, _, _ in
                throw StremioError.invalidCredentials
            },
            createLink: {
                StremioLinkChallenge(
                    code: "Ab12",
                    link: "https://link.stremio.com/Ab12",
                    qrcode: "https://link.stremio.com/Ab12"
                )
            },
            pollLink: { _ in nil },
            completeLink: { _, _ in
                throw StremioError.linkExpired
            },
            onAuthenticated: { _ in }
        ),
        onCancel: {}
    )
}
#endif
