import FeatureTwitchCore
import SwiftUI
import TwitchKit

/// Contrôles Twitch (qualité / chat / audio) — focusables, hors overlay chat.
public struct TwitchPlayerControls: View {
    @Bindable var session: TwitchPlaybackSessionModel
    var onClose: () -> Void

    @FocusState private var focused: Control?
    private enum Control: Hashable {
        case quality, chat, audio, close
        case qualityOption(String)
    }

    @State private var showsQualityMenu = false

    public var body: some View {
        VStack {
            Spacer()
            HStack(spacing: 16) {
                Button {
                    showsQualityMenu.toggle()
                } label: {
                    Label(qualityLabel, systemImage: "slider.horizontal.3")
                }
                .focused($focused, equals: .quality)

                Button {
                    session.toggleChat()
                } label: {
                    Label(session.chatVisible ? "Hide chat" : "Show chat", systemImage: "text.bubble")
                }
                .focused($focused, equals: .chat)

                Button {
                    session.toggleAudioOnly()
                } label: {
                    Label(session.isAudioOnly ? "Show video" : "Audio only", systemImage: "speaker.wave.2")
                }
                .focused($focused, equals: .audio)

                Button(action: onClose) {
                    Label("Close", systemImage: "xmark")
                }
                .focused($focused, equals: .close)
            }
            .padding(20)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .padding(.bottom, 36)
            .focusSection()

            if showsQualityMenu {
                qualityMenu
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .defaultFocus($focused, .quality)
        .onAppear { focused = .quality }
    }

    private var qualityLabel: String {
        if session.isAudioOnly { return "Audio" }
        if let id = session.selectedQualityID,
           let quality = session.menuQualities.first(where: { $0.id == id }) {
            return quality.shortLabel
        }
        return "Quality"
    }

    private var qualityMenu: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(session.menuQualities) { quality in
                Button {
                    session.selectQuality(id: quality.id)
                    showsQualityMenu = false
                } label: {
                    HStack {
                        Text(quality.shortLabel)
                        if quality.id == session.selectedQualityID {
                            Image(systemName: "checkmark")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .focused($focused, equals: .qualityOption(quality.id))
            }
        }
        .padding(16)
        .frame(maxWidth: 320)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding(.bottom, 24)
        .focusSection()
    }
}

#Preview("Quality controls") {
    TwitchPlayerControls(
        session: TwitchPlaybackSessionModel(
            stream: TwitchStreamCardModel(
                stream: TwitchStreamDTO(
                    id: "1",
                    userID: "1",
                    userLogin: "demo",
                    userName: "Demo",
                    title: "Demo stream",
                    viewerCount: 1200
                )
            )
        ),
        onClose: {}
    )
}
