import CoreModels
import FeatureTwitchCore
import SwiftUI
import TwitchKit

public struct TwitchPlayerScreen<Player: View>: View {
    let stream: TwitchStreamCardModel
    let settings: TwitchSettings
    let makePlayer: (TwitchPlaybackSessionModel) -> Player

    @State private var session: TwitchPlaybackSessionModel
    @State private var playbackSignpost: EnglobedSignposts.Token?
    @StateObject private var chat = TwitchChatClient()
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: FocusTarget?

    private enum FocusTarget: Hashable {
        case retry, usher, settings, close, controls
    }

    public init(
        stream: TwitchStreamCardModel,
        settings: TwitchSettings,
        makePlayer: @escaping (TwitchPlaybackSessionModel) -> Player
    ) {
        self.stream = stream
        self.settings = settings
        self.makePlayer = makePlayer
        _session = State(initialValue: TwitchPlaybackSessionModel(stream: stream, settings: settings))
    }

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch session.phase {
            case .idle:
                resolvingView("")
            case .resolving(let step):
                resolvingView(step)
            case .ready:
                playerChrome
            case .failed(let presentation):
                failureView(presentation)
            case .ended(let message):
                endedView(message)
            }
        }
        .navigationBarBackButtonHidden(true)
        .task(id: stream.id) {
            if let playbackSignpost {
                EnglobedSignposts.end(playbackSignpost)
            }
            playbackSignpost = EnglobedSignposts.begin(.startPlaybackTwitch)
            session.start()
        }
        .onChange(of: session.phase) { _, phase in
            guard let playbackSignpost else { return }
            switch phase {
            case .ready, .failed, .ended:
                EnglobedSignposts.end(playbackSignpost)
                self.playbackSignpost = nil
            default:
                break
            }
        }
        .onDisappear {
            if let playbackSignpost {
                EnglobedSignposts.end(playbackSignpost)
                self.playbackSignpost = nil
            }
            chat.disconnect()
            session.cancel()
        }
        .onChange(of: session.phase) { _, phase in
            if case .ready = phase {
                if session.chatVisible {
                    chat.connect(channel: stream.login)
                }
            } else {
                chat.disconnect()
            }
        }
        .onChange(of: session.chatVisible) { _, visible in
            if visible, case .ready = session.phase {
                chat.connect(channel: stream.login)
            } else {
                chat.disconnect()
            }
        }
        .onExitCommand {
            chat.disconnect()
            session.cancel()
            dismiss()
        }
    }

    private var playerChrome: some View {
        ZStack {
            makePlayer(session)

            if session.isAudioOnly {
                audioOnlyPoster
            }

            if session.chatVisible {
                TwitchChatOverlay(messages: chat.messages)
            }

            TwitchAdBlockOverlay(state: session.adBlock)

            if session.adBlock.showsDelayBanner {
                TwitchDelayBanner {
                    session.dismissDelayBanner()
                }
            }

            TwitchPlayerControls(session: session) {
                chat.disconnect()
                session.cancel()
                dismiss()
            }
            .focused($focused, equals: .controls)
        }
    }

    private var audioOnlyPoster: some View {
        VStack(spacing: 16) {
            TwitchRemoteImage(url: stream.thumbnailURL(width: 640, height: 360))
                .frame(width: 640, height: 360)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            Text(stream.title)
                .font(.title2.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("\(stream.displayName) · \(TwitchViewerFormatting.format(stream.viewerCount)) viewers")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.72))
        .allowsHitTesting(false)
    }

    private func resolvingView(_ step: String) -> some View {
        VStack(spacing: 16) {
            ProgressView()
            Text(step)
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(stream.displayName)
                .font(.title3.weight(.semibold))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .focusable()
        .focused($focused, equals: .close)
        .onAppear { focused = .close }
    }

    private func failureView(_ presentation: TwitchErrorPresentation) -> some View {
        VStack(spacing: 20) {
            Text(presentation.title)
                .font(.title2.weight(.semibold))
            Text(presentation.message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 640)

            HStack(spacing: 16) {
                if presentation.actions.contains(.retry) {
                    Button("Retry") { session.retry() }
                        .focused($focused, equals: .retry)
                }
                if presentation.actions.contains(.useUsherDirect) {
                    Button("Use Usher direct (ads possible)") { session.useUsherDirect() }
                        .focused($focused, equals: .usher)
                }
                if presentation.actions.contains(.openProxySettings) {
                    Button("Proxy settings") { dismiss() }
                        .focused($focused, equals: .settings)
                }
                Button("Close") {
                    session.cancel()
                    dismiss()
                }
                .focused($focused, equals: .close)
            }
            .focusSection()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .defaultFocus($focused, presentation.actions.contains(.retry) ? .retry : .close)
        .onAppear { focused = presentation.actions.contains(.retry) ? .retry : .close }
    }

    private func endedView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Text(message)
                .font(.title2.weight(.semibold))
            Button("Back to Twitch") {
                dismiss()
            }
            .focused($focused, equals: .close)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { focused = .close }
    }
}
