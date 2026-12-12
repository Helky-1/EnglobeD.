import AetherEngine
import AVFoundation
import FeaturePlayback

/// Upstream AetherEngine 7.82.0 has no `NativeItemVolumeGain`. Volume Boost via
/// the native HLS gain path is unsupported; callers keep the FeaturePlayback
/// plumbing and receive nil / unsupported results.
public enum PlozzigenNativeGain {
    @MainActor public static func makeHLSAsset(_ source: NativeGainAssetSource) -> AVURLAsset? {
        nil
    }

    @MainActor public static func read(
        player: AVPlayer, item: AVPlayerItem, isHLS: Bool
    ) async throws -> (any NativePlaybackGainOutput)? {
        nil
    }
}
