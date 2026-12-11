import FeatureTwitchCore
import SwiftUI
import TwitchKit

/// Overlay chat lecture seule — jamais focusable (télécommande intacte).
public struct TwitchChatOverlay: View {
    let messages: [TwitchChatMessage]
    var widthFraction: CGFloat = 0.28

    public init(messages: [TwitchChatMessage], widthFraction: CGFloat = 0.28) {
        self.messages = messages
        self.widthFraction = widthFraction
    }

    public var body: some View {
        GeometryReader { geo in
            VStack(alignment: .leading, spacing: 0) {
                Text("Chat")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(messages) { message in
                                TwitchChatMessageRow(message: message)
                                    .id(message.id)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                    }
                    .onChange(of: messages.last?.id) { _, id in
                        guard let id else { return }
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(id, anchor: .bottom)
                        }
                    }
                }
            }
            .frame(width: geo.size.width * widthFraction)
            .frame(maxHeight: .infinity, alignment: .trailing)
            .background(.ultraThinMaterial.opacity(0.92))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .focusable(false)
    }
}

struct TwitchChatMessageRow: View {
    let message: TwitchChatMessage

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Text(message.username)
                .font(.caption2.weight(.bold))
                .foregroundStyle(color(for: message.colorHex))
            chatBody
        }
    }

    @ViewBuilder
    private var chatBody: some View {
        // Emotes via AsyncImage bornée ; texte inline simplifié.
        WrappingChatSegments(segments: message.segments)
    }

    private func color(for hex: String?) -> Color {
        guard let hex, let parsed = Color(twitchHex: hex) else { return .cyan }
        return parsed
    }
}

private struct WrappingChatSegments: View {
    let segments: [TwitchChatSegment]

    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                switch segment {
                case .text(let text):
                    Text(text)
                        .font(.caption2)
                        .foregroundStyle(.primary)
                case .emote(_, let url):
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase {
                            image.resizable().scaledToFit()
                        } else {
                            Color.clear
                        }
                    }
                    .frame(width: 22, height: 22)
                }
            }
        }
    }
}

private extension Color {
    init?(twitchHex: String) {
        var value = twitchHex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let int = Int(value, radix: 16) else { return nil }
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self = Color(red: r, green: g, blue: b)
    }
}

#Preview("Chat overlay") {
    ZStack {
        Color.black
        TwitchChatOverlay(messages: [
            TwitchChatMessage(
                username: "viewer",
                colorHex: "#FF7F50",
                text: "Hello world",
                segments: [.text("Hello world")]
            )
        ])
    }
}
