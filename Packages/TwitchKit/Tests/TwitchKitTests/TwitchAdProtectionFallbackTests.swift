import Foundation
import Testing
@testable import TwitchKit

@Suite("Twitch ad protection fallback order")
struct TwitchAdProtectionFallbackTests {

    @Test func delayUsesVodPreferenceMuteAndOffDoNot() {
        #expect(TwitchAdProtectionMode.delay.prefersVodDelay)
        #expect(TwitchAdProtectionMode.mute.prefersVodDelay == false)
        #expect(TwitchAdProtectionMode.off.prefersVodDelay == false)
        #expect(TwitchAdProtectionMode.delay.monitorsAds)
        #expect(TwitchAdProtectionMode.mute.monitorsAds)
        #expect(TwitchAdProtectionMode.off.monitorsAds == false)
    }

    @Test func deliveryCasesMatchResolutionStages() {
        #expect(TwitchPlaybackDelivery.communityProxy.rawValue == "communityProxy")
        #expect(TwitchPlaybackDelivery.vodDelay.rawValue == "vodDelay")
        #expect(TwitchPlaybackDelivery.usher.rawValue == "usher")
    }
}
