import CoreModels
import EnginePlozzigen
import FeaturePlayback
import FeatureTwitch
import FeatureTwitchCore
import SwiftUI

/// Composition AppShell : onglet Twitch + moteur live Plozzigen.
struct TwitchShellDestination: View {
    let isActive: Bool
    let preferencesNamespace: String?

    var body: some View {
        TwitchRootView(preferencesNamespace: preferencesNamespace) { session in
            TwitchLivePlayerHost(session: session, preferencesNamespace: preferencesNamespace)
        }
        .opacity(isActive ? 1 : 1)
    }
}

/// Monte `LiveChannelPlayerView` dès qu’une URL + headers sont prêts.
private struct TwitchLivePlayerHost: View {
    @Bindable var session: TwitchPlaybackSessionModel
    let preferencesNamespace: String?

    var body: some View {
        Group {
            if let url = session.playbackURL {
                LiveChannelPlayerView(
                    channelID: session.stream.id,
                    title: session.stream.displayName,
                    streamURL: url,
                    logoURL: session.stream.thumbnailURL(width: 320, height: 180),
                    httpHeaders: session.httpHeaders,
                    makeEngine: {
                        try PlozzigenVideoEngine(
                            liveBufferPreference: { LivePlaybackBufferStore().load() },
                            videoUpscalingPreference: { [preferencesNamespace] in
                                PlaybackSettingsStore(namespace: preferencesNamespace).load().videoUpscaling
                            },
                            playbackPreferences: PlaybackPreferencesStore(namespace: preferencesNamespace)
                        )
                    },
                    onPreviousChannel: {},
                    onNextChannel: {},
                    isFavorite: false,
                    canToggleFavorite: false,
                    onToggleFavorite: {},
                    isExpanded: true,
                    usesNativeFullscreen: true,
                    isActive: true,
                    onReturnToGuide: {
                        session.cancel()
                    },
                    onPlaybackFailed: { _ in
                        session.markEnded(message: "Playback failed.")
                    },
                    isAudible: session.isPlayerAudible
                )
                .id("\(session.stream.id)-\(url.absoluteString)-\(session.selectedQualityID ?? "auto")")
            } else {
                Color.black
            }
        }
    }
}
