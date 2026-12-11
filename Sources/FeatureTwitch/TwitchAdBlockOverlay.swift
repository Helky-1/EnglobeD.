import FeatureTwitchCore
import SwiftUI

public struct TwitchAdBlockOverlay: View {
    let state: TwitchAdBlockState

    public init(state: TwitchAdBlockState) {
        self.state = state
    }

    public var body: some View {
        Group {
            if state.showsFullScreenOverlay {
                ZStack {
                    Color.black.opacity(0.88)
                    VStack(spacing: 12) {
                        Image(systemName: "speaker.slash.fill")
                            .font(.largeTitle)
                        Text("Ad break")
                            .font(.title2.weight(.semibold))
                        Text(state.rollType.map { "\($0) — playback muted" } ?? "Playback muted during this ad")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(.white)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityLabel("Ad break, playback muted")
            }
        }
    }
}

public struct TwitchDelayBanner: View {
    var onDismiss: () -> Void

    public var body: some View {
        HStack {
            Label("Delay ~32 s", systemImage: "clock")
                .font(.caption.weight(.semibold))
            Spacer()
            Button("Hide", action: onDismiss)
                .font(.caption)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: Capsule())
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(true)
    }
}

#Preview("Ad overlay") {
    TwitchAdBlockOverlay(state: TwitchAdBlockState(isPlayingAd: true, isMutedForAd: true, rollType: "midroll"))
}
