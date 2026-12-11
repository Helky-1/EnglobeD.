import CoreUI
import FeatureTwitchCore
import SwiftUI

struct TwitchStreamCardView: View {
    let card: TwitchStreamCardModel
    var cacheBust: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                TwitchRemoteImage(url: card.thumbnailURL(width: 640, height: 360, cacheBust: cacheBust))
                    .aspectRatio(16 / 9, contentMode: .fill)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .background(Color.secondary.opacity(0.2))

                if card.isLive {
                    Text("LIVE")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.red.opacity(0.92), in: RoundedRectangle(cornerRadius: 4))
                        .foregroundStyle(.white)
                        .padding(8)
                        .accessibilityHidden(true)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: PlozzTheme.Metrics.Radius.control))

            Text(card.title)
                .font(.callout.weight(.semibold))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                Text(card.displayName)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(TwitchViewerFormatting.format(card.viewerCount))
                    .font(.caption)
                    .plozzForeground(.secondary)
                    .monospacedDigit()
            }

            HStack(spacing: 8) {
                if let game = card.gameName, !game.isEmpty {
                    Text(game)
                        .font(.caption2)
                        .plozzForeground(.secondary)
                        .lineLimit(1)
                }
                if let language = card.language, !language.isEmpty {
                    Text(language.uppercased())
                        .font(.caption2.weight(.semibold))
                        .plozzForeground(.secondary)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.accessibilityLabel)
    }
}

struct TwitchCategoryCardView: View {
    let card: TwitchCategoryCardModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TwitchRemoteImage(url: card.boxArtURL())
                .aspectRatio(3 / 4, contentMode: .fill)
                .frame(width: 160, height: 214)
                .clipped()
                .background(Color.secondary.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: PlozzTheme.Metrics.Radius.control))
            Text(card.name)
                .font(.caption.weight(.semibold))
                .lineLimit(2)
                .frame(width: 160, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(card.name)
    }
}

/// Twitch CDN artwork is public HTTPS — use `AsyncImage` (same pattern as Live TV program art).
struct TwitchRemoteImage: View {
    let url: URL?

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image.resizable().scaledToFill()
            case .failure:
                Color.secondary.opacity(0.2)
            case .empty:
                Color.secondary.opacity(0.15)
            @unknown default:
                Color.secondary.opacity(0.15)
            }
        }
    }
}
