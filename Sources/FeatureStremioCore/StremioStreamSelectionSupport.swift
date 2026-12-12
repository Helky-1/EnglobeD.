import CoreModels
import Foundation
import StremioKit

/// Pure helpers for the Stremio version/stream picker (no SwiftUI).
public enum StremioStreamSelectionSupport {
    public static let maxAutomaticFailoverAttempts = 1

    /// Maps progressive addon groups into MediaVersions for the existing picker.
    public static func versions(
        from groups: [AddonStreams],
        startingIndex: Int = 0
    ) -> [MediaVersion] {
        var versions: [MediaVersion] = []
        var index = startingIndex
        for group in groups {
            for resolved in group.streams {
                versions.append(
                    // ProviderStremio mapping is the source of truth for labels/blocks.
                    // This helper only exists for Feature-layer tests without UI.
                    MediaVersion(
                        id: "stremio-stream:\(group.addonID):\(index)",
                        name: versionLabel(addonName: group.addonName, stream: resolved.stream),
                        fileName: resolved.stream.behaviorHints.filename,
                        sizeBytes: resolved.stream.behaviorHints.videoSize,
                        isDefault: index == startingIndex && resolved.playability.isPlayable,
                        selectionBlockReason: blockReason(for: resolved.playability)
                    )
                )
                index += 1
            }
        }
        return versions
    }

    public static func blockReason(for playability: StreamPlayability) -> String? {
        switch playability {
        case .directHTTP: return nil
        case .torrent: return "Torrent streams are not supported"
        case .youtube: return "YouTube streams are not supported"
        case .external: return "External links are not supported"
        case .unsupported: return "This stream cannot be played"
        }
    }

    public static func accessibilityHint(for playability: StreamPlayability) -> String? {
        blockReason(for: playability)
    }

    public static func autoSelection(in groups: [AddonStreams]) -> ResolvedStream? {
        StreamResolver.autoSelection(StreamResolution(groups: groups))
    }

    /// After an engine failure, propose the next direct HTTP stream once in auto mode.
    public static func nextAutomaticCandidate(
        after failedID: String?,
        groups: [AddonStreams],
        attemptsAlready: Int
    ) -> ResolvedStream? {
        guard attemptsAlready < maxAutomaticFailoverAttempts else { return nil }
        let playable = groups.flatMap(\.streams).filter { $0.playability == .directHTTP }
        guard !playable.isEmpty else { return nil }
        if let failedID,
           let index = playable.firstIndex(where: { streamIdentity($0) == failedID }),
           index + 1 < playable.count {
            return playable[index + 1]
        }
        return playable.first
    }

    public static func streamIdentity(_ resolved: ResolvedStream) -> String {
        resolved.stream.url
            ?? resolved.stream.ytId
            ?? resolved.stream.infoHash
            ?? resolved.stream.externalUrl
            ?? resolved.stream.id
    }

    private static func versionLabel(addonName: String, stream: StremioKit.Stream) -> String {
        let secondary = [stream.title ?? stream.description]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let parts = [addonName].filter { !$0.isEmpty } + secondary
        return parts.isEmpty ? "Stream" : parts.joined(separator: "\n")
    }
}
