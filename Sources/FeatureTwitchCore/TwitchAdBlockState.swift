import Foundation
import TwitchKit

public struct TwitchAdBlockState: Equatable, Sendable {
    public var isPlayingAd: Bool
    public var rollType: String?
    public var isMutedForAd: Bool
    public var showsDelayBanner: Bool
    public var delayBannerDismissed: Bool

    public init(
        isPlayingAd: Bool = false,
        rollType: String? = nil,
        isMutedForAd: Bool = false,
        showsDelayBanner: Bool = false,
        delayBannerDismissed: Bool = false
    ) {
        self.isPlayingAd = isPlayingAd
        self.rollType = rollType
        self.isMutedForAd = isMutedForAd
        self.showsDelayBanner = showsDelayBanner
        self.delayBannerDismissed = delayBannerDismissed
    }

    public static let clear = TwitchAdBlockState()

    public var shouldMutePlayer: Bool { isMutedForAd && isPlayingAd }

    public var showsFullScreenOverlay: Bool { isPlayingAd && isMutedForAd }

    public mutating func apply(probe: TwitchAdProbeResult, monitorsAds: Bool) {
        guard monitorsAds else {
            isPlayingAd = false
            rollType = nil
            isMutedForAd = false
            return
        }
        isPlayingAd = probe.isPlayingAd
        rollType = probe.rollType
        isMutedForAd = probe.isPlayingAd
    }

    public mutating func reset() {
        self = .clear
    }

    public mutating func dismissDelayBanner() {
        delayBannerDismissed = true
        showsDelayBanner = false
    }
}
