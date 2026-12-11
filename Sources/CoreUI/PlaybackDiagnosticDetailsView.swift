#if canImport(SwiftUI)
import CoreModels
import SwiftUI

/// The app supplies its Settings form so error surfaces don't depend on the reporting SDK.
@MainActor public protocol DiagnosticSubmissionFormProviding {
    func form(for report: PlaybackDiagnosticReport) -> AnyView
}

public extension EnvironmentValues {
    @Entry var diagnosticSubmissionForm: (any DiagnosticSubmissionFormProviding)?
    @Entry var episodeRailDiagnostics: EpisodeRailDiagnosticStore?
}

public struct PlaybackDiagnosticDetailsView: View {
    // Keep the error paired with the draft even if its source refreshes while Details is open.
    @State private var report: PlaybackDiagnosticReport
    private let onRetry: (() -> Void)?
    @Environment(\.diagnosticSubmissionForm) private var submission
    @Environment(\.themePalette) private var palette

    public init(report: PlaybackDiagnosticReport, onRetry: (() -> Void)? = nil) {
        _report = State(initialValue: report)
        self.onRetry = onRetry
    }

    private var supportText: String { // l10n:content — technical support report
        let version = AppVersionIdentity.current
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let platform = "tvOS"
        return report.supportText
            + "\napp_version=\(version.displayVersion)\napp_build=\(version.build)"
            + "\nplatform=\(platform)\nos_version=\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Details")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                if let message = report.message {
                    Text(message).font(.body).fixedSize(horizontal: false, vertical: true)
                }
                if case .library(let diagnostic) = report {
                    ForEach(Array(diagnostic.failures.enumerated()), id: \.offset) { _, failure in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(failure.section.title).font(.headline)
                            InlineErrorMessage(Text(failure.error.userMessage))
                        }
                    }
                }
                if case .onDemand(let error, _, _, _, _, _, _) = report,
                   case .playback(let failure) = error,
                   failure.engineFailure != .sourceRefused, failure.engineFailure != .nativeItemFailed,
                   let reason = failure.engineFailure?.message, reason != report.message {
                    Text(reason).font(.callout).foregroundStyle(.secondary)
                }
                if let onRetry {
                    Button("Try Again", action: onRetry)
                        .plozzActionButton()
                        .accessibilityIdentifier("content-failure-retry")
                }
                submission?.form(for: report)
                Text(verbatim: supportText)
                    .font(.system(.body, design: .monospaced))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(24)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 18))
                    .focusable()
                    .accessibilityIdentifier("playback-diagnostic-report")
                Text("Sharing is optional. This report excludes server addresses, credentials, account names, and media titles.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: 1_000, alignment: .leading)
            .padding(32)
            .frame(maxWidth: .infinity)
        }
        .background { SettingsPageBackground() }
        .tint(palette.primaryText)
    }
}

public struct PlaybackDiagnosticDetailsSheet: View {
    private let report: PlaybackDiagnosticReport
    private let onRetry: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    public init(report: PlaybackDiagnosticReport, onRetry: (() -> Void)? = nil) {
        self.report = report
        self.onRetry = onRetry
    }

    public var body: some View {
        NavigationStack {
            PlaybackDiagnosticDetailsView(report: report, onRetry: onRetry)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}
#endif
