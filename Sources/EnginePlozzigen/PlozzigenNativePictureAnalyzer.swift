import AetherEngine
import AVFoundation
import CoreModels
import FeaturePlayback

/// Upstream AetherEngine 7.82.0 has no `NativeActivePictureAnalyzer`. Keep the
/// FeaturePlayback hook so composition still injects an analyzer, but report
/// unsupported until a host-local detector is wired.
@MainActor
public final class PlozzigenNativePictureAnalyzer: NativeVideoActivePictureAnalyzing {
    public init() {}

    public func sample(
        player: AVPlayer, generation: UInt64, dynamicRange: SourceDynamicRange?
    ) async -> VideoActivePictureState {
        .unsupported
    }

    public func stop() {}
}
