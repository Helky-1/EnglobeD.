import Foundation

/// Diagnostic submission outcomes. Englobed has no remote crash/diagnostics
/// endpoint (Sentry removed); sends always fail closed.
public enum DiagnosticSubmission: Equatable, Sendable {
    case sent(DiagnosticReference)
    case unconfirmed(DiagnosticReference)
    case reportWithoutMessage(DiagnosticReference)
    case failed

    public var isSent: Bool {
        if case .sent = self { return true }
        return false
    }
}

/// On-demand technical reports. Without a crash-reporting pipe, submissions
/// never leave the device.
public enum CrashDiagnostics {
    public static func normalizedNote(_ note: String?) -> String? {
        guard let note = note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty else {
            return nil
        }
        if note.hasPrefix("format=plozz-"),
           note.split(whereSeparator: \.isWhitespace).allSatisfy({ $0.contains("=") }) {
            return nil
        }
        return note
    }

    @MainActor
    @discardableResult
    public static func send(
        note: String? = nil,
        issue: PlaybackDiagnosticReport? = nil,
        episodeRail: EpisodeRailDiagnostic? = nil
    ) async -> DiagnosticSubmission {
        _ = (note, issue, episodeRail)
        return .failed
    }
}
