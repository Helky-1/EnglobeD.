#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreNetworking
import CoreUI
import CrashReporting

struct DiagnosticSubmissionStatus: View {
    let result: DiagnosticSubmission
    @State private var copied = false
    @ScaledMetric(relativeTo: .body) private var markSize: CGFloat = 17

    var body: some View {
        switch result {
        case .failed:
            InlineErrorMessage(Text(SettingsCopy.diagnosticSubmissionFailed))
        case .sent(let reference), .unconfirmed(let reference), .reportWithoutMessage(let reference):
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Report code").settingsHelperText()
                    HStack(spacing: PlozzTheme.Spacing.xxSmall) {
                        Text(verbatim: reference.code)
                            .font(.system(.title2, design: .monospaced).weight(.semibold))
                            .speechSpellsOutCharacters()
                            .accessibilityIdentifier("diagnostics-reference")
                    }
                }
                if case .unconfirmed = result {
                    InlineErrorMessage(Text("Couldn’t confirm delivery. Check your connection and try again."))
                } else if case .reportWithoutMessage = result {
                    InlineErrorMessage(Text("Diagnostics arrived, but your message wasn’t confirmed. Try again."))
                }
                Text("Include this code in your bug report.").settingsHelperText()
            }
            .padding(.vertical, 8)
        }
    }
}


public struct IssueDiagnosticSubmissionForm: DiagnosticSubmissionFormProviding {
    private let sharingEnabled: Binding<Bool>
    private let isConfigured: Bool
    private let submit: @MainActor (String, PlaybackDiagnosticReport) async -> DiagnosticSubmission

    public init(
        sharingEnabled: Binding<Bool>, isConfigured: Bool,
        submit: @escaping @MainActor (String, PlaybackDiagnosticReport) async -> DiagnosticSubmission = {
            await CrashDiagnostics.send(note: $0, issue: $1)
        }
    ) {
        self.sharingEnabled = sharingEnabled
        self.isConfigured = isConfigured
        self.submit = submit
    }

    public func form(for report: PlaybackDiagnosticReport) -> AnyView {
        AnyView(SendDiagnosticsCard(sharingEnabled: sharingEnabled, isConfigured: isConfigured) { note in
            await submit(note, report)
        })
    }
}

struct SendDiagnosticsCard: View {
    @Binding var sharingEnabled: Bool
    let isConfigured: Bool
    var submit: (@MainActor (String) async -> DiagnosticSubmission)?
    @Environment(\.episodeRailDiagnostics) private var episodeDiagnostics
    @State private var status: DiagnosticSubmission?
    @State private var isSending = false
    @State private var message: String = ""   // l10n:content — user-typed message text

    var body: some View {
        let note = CrashDiagnostics.normalizedNote(message)
        SettingsPanel(title: "Send Diagnostics") {
            VStack(alignment: .leading, spacing: 18) {
                TextField(text: $message) {
                    Text(SettingsCopy.diagnosticsMessage)
                }
                .accessibilityIdentifier("diagnostics-message")
                .disabled(!isConfigured || isSending)

                HStack(spacing: 16) {
                    DiagnosticsSendButton(
                        sharingEnabled: $sharingEnabled, isConfigured: isConfigured,
                        hasMessage: note != nil,
                        isSending: isSending, isSubmitted: status?.isSent == true
                    ) {
                        guard !isSending, sharingEnabled, let note else { return }
                        isSending = true
                        status = nil
                        let selection = episodeDiagnostics?.lastSelection
                        Task {
                            defer { isSending = false }
                            let result: DiagnosticSubmission
                            if let submit { result = await submit(note) }
                            else { result = await CrashDiagnostics.send(note: note, episodeRail: selection) }
                            if sharingEnabled && result.isSent { message = "" }
                            status = sharingEnabled ? result : nil
                        }
                    }
                    DiagnosticsInfoButton()
                }

                if let status { DiagnosticSubmissionStatus(result: status) }
                if !isConfigured {
                    Text(SettingsCopy.diagnosticSharingUnavailable).settingsHelperText()
                } else if !sharingEnabled {
                    Text(SettingsCopy.diagnosticSharingRequired).settingsHelperText()
                } else if note == nil && !message.isEmpty {
                    Text(SettingsCopy.diagnosticsDescriptionRequired).settingsHelperText()
                }
            }
        }
        .onChange(of: message) { if !message.isEmpty { status = nil } }
        .onChange(of: sharingEnabled) { status = nil }
    }
}
#endif
