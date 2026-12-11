#if canImport(SwiftUI)
import CoreModels
import SwiftUI

public struct HeroLogoSizePreview: View {
    @Environment(\.plozzHeroBaseTextScale) private var appTextScale
    let size: HeroLogoSize
    let surface: HeroLogoSizing.Surface
    let layout: HeroLogoSizing.Layout
    let textSize: HeroTextSize
    let cornerRadius: CGFloat

    public init(
        size: HeroLogoSize, surface: HeroLogoSizing.Surface, layout: HeroLogoSizing.Layout,
        textSize: HeroTextSize = .default,
        cornerRadius: CGFloat = PlozzTheme.Metrics.Radius.content
    ) {
        self.size = size
        self.surface = surface
        self.layout = layout
        self.textSize = textSize
        self.cornerRadius = cornerRadius
    }

    private var mobile: Bool { layout == .compact || layout == .regular }
    private var screen: CGSize {
        mobile ? CGSize(width: layout == .compact ? 390 : 820, height: 360)
            : CGSize(width: 1920, height: surface == .detail ? 1440 : 1080)
    }

    public var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / screen.width
            scene
                .frame(width: screen.width, height: screen.height, alignment: mobile ? .center : .topLeading)
                .scaleEffect(scale, anchor: .topLeading)
                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
                .clipped()
        }
        .aspectRatio(screen.width / screen.height, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    @ViewBuilder private var scene: some View {
        if surface == .detail && !mobile {
            detailScene
        } else {
            HomeLayoutSwatch(style: surface == .showcase ? .followsFocus : .carousel,
                            cornerRadius: 0, logoSize: size, textSize: textSize)
        }
    }

    private var detailScene: some View {
        let scale = PlozzTypography.scale(local: textSize.scale, app: appTextScale)
        let metadataScale = PlozzTypography.heroMetadataScale(local: textSize.scale, app: appTextScale)
        return ZStack(alignment: .topLeading) {
            Color.black
            HomePreviewBackdrop(style: .carousel, size: CGSize(width: 1920, height: 1080))
            VStack(alignment: .leading, spacing: 100) {
                detailHeader(scale: scale, metadataScale: metadataScale)
                    .frame(maxHeight: .infinity, alignment: .bottomLeading)
                detailEpisodes(scale: scale)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 24)
                    .frame(minHeight: 440, alignment: .topLeading)
            }
            .padding(.leading, 80)
            .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        }
    }

    private func detailHeader(scale: CGFloat, metadataScale: CGFloat) -> some View {
        let descriptionWidth = HeroDescriptionFactsLayout.minimumWidth
        return HStack(alignment: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 24) {
                HeroLogoPreviewWordmark(size: size, layout: layout)
                HeroPreviewMetadata(scale: metadataScale)
                HeroPreviewSynopsis(scale: scale, lines: PlozzTypography.detailDescriptionLines)
                HeroPreviewActions()
            }
            .frame(width: descriptionWidth, alignment: .leading)
            .frame(width: 1320, alignment: .leading)
            VStack(alignment: .leading, spacing: 16 * metadataScale) {
                Capsule().fill(.white.opacity(0.4)).frame(width: 400, height: 18 * metadataScale)
                Capsule().fill(.white.opacity(0.4)).frame(width: 320, height: 18 * metadataScale)
            }
        }
    }

    private func detailEpisodes(scale: CGFloat) -> some View {
        let episodeTitle = PlozzTypography.episodeTitle.scaled(by: scale)
        return HStack(alignment: .top, spacing: EpisodeColumnCard.trailingSpacing) {
            ForEach(0..<4) { index in
                VStack(alignment: .leading, spacing: 12) {
                    HomePreviewArtwork()
                        .frame(width: EpisodeColumnCard.artworkSize.width, height: EpisodeColumnCard.artworkSize.height)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    Text("Episode \(index + 1)")
                        .font(.system(size: episodeTitle.pointSize, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    HeroPreviewSynopsis(scale: scale, lines: 3)
                }
                .frame(width: EpisodeColumnCard.artworkSize.width, alignment: .leading)
            }
        }
    }

}

struct HeroPreviewMetadata: View {
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 16 * scale) {
            MediaBadgeChip(badge: MediaBadge("TV-14", style: .rating))
            Text("Adventure")
                .font(.system(size: PlozzTypography.heroMetadata.scaled(by: scale).pointSize, weight: .medium))
                .foregroundStyle(.white)
        }
        .environment(\.themePalette, .dark)
        .environment(\.metadataTextScale, scale)
    }
}

struct HeroPreviewSynopsis: View {
    let scale: CGFloat
    let lines: Int

    static let synopsis = LocalizedStringResource(
        "A radio operator follows a faint signal to a weather station that closed years ago. Every night it broadcasts the next day’s forecast, in the voice of someone she knows.",
        comment: "Fictional series synopsis in the text-size preview. The radio operator recognizes the voice on the broadcast."
    )

    var body: some View {
        let style = PlozzTypography.heroDescription.scaled(by: scale)
        Text(Self.synopsis)
            .font(.system(size: style.pointSize))
            .foregroundStyle(.white.opacity(0.85))
            .lineSpacing(style.lineSpacing)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Passive sample labels: the Settings card, not the illustrated actions, owns focus.
struct HeroPreviewActions: View {
    var showsHomeActions = false

    var body: some View {
        HStack(spacing: 24) {
            PlayResumeButtonLabel(title: "Play", progress: nil, remainingText: nil, onLight: true)
                .font(.body)
                .fixedSize()
                .foregroundStyle(.black)
                .padding(.horizontal, 30)
                .frame(minHeight: 70)
                .background(.white, in: Capsule())
            icon("bookmark")
            if showsHomeActions {
                icon("info.circle")
                icon("chevron.forward")
            }
        }
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 28, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 70, height: 70)
            .background(.white.opacity(0.18), in: Circle())
    }
}

struct HeroLogoPreviewWordmark: View {
    let size: HeroLogoSize
    let layout: HeroLogoSizing.Layout
    var availableWidth: CGFloat = .infinity

    var fittedSize: CGSize {
        let box = HeroLogoSizing.box(for: layout, size: size, availableWidth: availableWidth)
        return HeroLogoFit.fittedSize(
            for: CGSize(width: 600, height: 110), maxWidth: box.width, maxHeight: box.height,
            coverage: 0.32, constrainsToBounds: layout.constrainsToBounds
        )
    }

    var body: some View {
        Text(verbatim: "NORTHSTAR")
            .font(.system(size: 82, weight: .black, design: .serif))
            .tracking(4)
            .foregroundStyle(.white)
            .fixedSize()
            .frame(width: 600, height: 110, alignment: layout == .regular ? .leading : .center)
            .scaleEffect(fittedSize.width / 600, anchor: .topLeading)
            .frame(width: fittedSize.width, height: fittedSize.height, alignment: .topLeading)
    }
}
#endif
