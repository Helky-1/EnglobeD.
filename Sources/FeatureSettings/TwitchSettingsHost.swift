import FeatureTwitch
import FeatureTwitchCore
import SwiftUI
import TwitchKit

/// Host réglages Twitch : état compte + préférences profil.
struct TwitchSettingsHost: View {
    let preferencesNamespace: String?

    @State private var settingsModel: TwitchSettingsModel
    @State private var linkModel: TwitchLinkSessionModel
    @State private var showsLink = false
    @State private var displayName: String?
    @State private var isLinked = false
    @State private var accountRefreshID = UUID()
    @State private var pendingUnlink = false

    init(preferencesNamespace: String?) {
        self.preferencesNamespace = preferencesNamespace
        let client = LiveTwitchBrowsingClient()
        _settingsModel = State(
            initialValue: TwitchSettingsModel(store: TwitchSettingsStore(namespace: preferencesNamespace))
        )
        _linkModel = State(initialValue: TwitchLinkSessionModel(client: client))
    }

    var body: some View {
        Group {
            if showsLink {
                TwitchLinkView(model: linkModel) {
                    showsLink = false
                    accountRefreshID = UUID()
                }
            } else {
                TwitchSettingsView(
                    settingsModel: settingsModel,
                    linkedDisplayName: displayName,
                    isLinked: isLinked,
                    onLink: {
                        showsLink = true
                        linkModel.start()
                    },
                    onUnlink: {
                        pendingUnlink = true
                    }
                )
            }
        }
        .task {
            await linkModel.bootstrap()
            syncCustomProxyStore()
        }
        .task(id: accountRefreshID) {
            await refreshAccount()
        }
        .task(id: pendingUnlink) {
            guard pendingUnlink else { return }
            try? await linkModel.unlink()
            pendingUnlink = false
            accountRefreshID = UUID()
        }
        .onChange(of: settingsModel.settings.customProxyTemplate) { _, _ in
            syncCustomProxyStore()
        }
        .onChange(of: linkModel.phase) { _, phase in
            if case .connected = phase {
                showsLink = false
                accountRefreshID = UUID()
            }
        }
    }

    private func refreshAccount() async {
        let client = LiveTwitchBrowsingClient()
        await client.bootstrap()
        isLinked = await client.isLinked
        displayName = await client.linkedDisplayName
    }

    private func syncCustomProxyStore() {
        let template = settingsModel.settings.customProxyTemplate
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if template.isEmpty {
            TwitchProxyConfig.store.removeObject(forKey: TwitchProxyConfig.customPlaylistProxyURLKey)
        } else {
            TwitchProxyConfig.store.set(template, forKey: TwitchProxyConfig.customPlaylistProxyURLKey)
        }
    }
}
