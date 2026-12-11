import CoreUI
import FeatureTwitchCore
import SwiftUI

/// Racine de l’onglet Twitch : lien compte → catalogue → lecture.
public struct TwitchRootView<Player: View>: View {
    private let preferencesNamespace: String?
    private let browsing: any TwitchBrowsingClient
    private let makePlayer: (TwitchPlaybackSessionModel) -> Player

    @State private var linkModel: TwitchLinkSessionModel
    @State private var catalogModel: TwitchCatalogModel
    @State private var settingsModel: TwitchSettingsModel
    @State private var path = NavigationPath()
    @State private var forceRelink = false

    public init(
        preferencesNamespace: String? = nil,
        client: (any TwitchBrowsingClient)? = nil,
        @ViewBuilder makePlayer: @escaping (TwitchPlaybackSessionModel) -> Player
    ) {
        let browsing = client ?? LiveTwitchBrowsingClient()
        self.preferencesNamespace = preferencesNamespace
        self.browsing = browsing
        self.makePlayer = makePlayer
        _linkModel = State(initialValue: TwitchLinkSessionModel(client: browsing))
        _catalogModel = State(initialValue: TwitchCatalogModel(client: browsing))
        _settingsModel = State(
            initialValue: TwitchSettingsModel(store: TwitchSettingsStore(namespace: preferencesNamespace))
        )
    }

    public var body: some View {
        NavigationStack(path: $path) {
            rootContent
                .navigationDestination(for: TwitchStreamCardModel.self) { stream in
                    TwitchPlayerScreen(
                        stream: stream,
                        settings: settingsModel.settings,
                        makePlayer: makePlayer
                    )
                }
                .navigationDestination(for: TwitchCategoryCardModel.self) { category in
                    TwitchCategoryStreamsView(
                        model: TwitchCategoryStreamsModel(category: category, client: browsing),
                        onSelect: { path.append($0) }
                    )
                }
                .navigationDestination(for: TwitchSearchRoute.self) { _ in
                    TwitchSearchView(
                        model: TwitchSearchModel(client: browsing),
                        onSelect: { path.append($0) }
                    )
                }
        }
        .task {
            await linkModel.bootstrap()
            await catalogModel.bootstrap()
        }
        .onChange(of: linkModel.phase) { _, phase in
            if case .connected = phase {
                forceRelink = false
                path = NavigationPath()
            }
        }
    }

    @ViewBuilder
    private var rootContent: some View {
        if forceRelink {
            TwitchLinkView(model: linkModel)
        } else {
            switch linkModel.phase {
            case .connected:
                TwitchCatalogView(
                    model: catalogModel,
                    needsReauthentication: catalogModel.needsReauthentication,
                    onRefresh: { await catalogModel.refresh(preserveSelection: true) },
                    onSelectStream: { path.append($0) },
                    onSelectCategory: { path.append($0) },
                    onOpenSearch: { path.append(TwitchSearchRoute()) },
                    onRelink: {
                        forceRelink = true
                        linkModel.start()
                    }
                )
                .task(id: "twitch-catalog-visible") {
                    await catalogModel.runPeriodicRefreshWhileVisible()
                }
            default:
                TwitchLinkView(model: linkModel)
            }
        }
    }
}

public struct TwitchSearchRoute: Hashable, Sendable {}
