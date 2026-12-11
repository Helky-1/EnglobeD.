#if canImport(SwiftUI)
import CoreModels
import CoreUI
import SwiftUI

public struct CrashReportingConsentView: View {
    @Environment(\.themePalette) private var palette

    private let onChoice: (Bool) -> Void

    public init(onChoice: @escaping (Bool) -> Void) {
        self.onChoice = onChoice
    }

    public var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 32)
                    SettingsPanel(contentPadding: cardPadding) {
                        CrashReportingConsentPrompt(onChoice: onChoice)
                            .frame(maxWidth: .infinity)
                    }
                    .accessibilityIdentifier("diagnostics-consent-card")
                    .overlay(alignment: .topTrailing) {
                        DiagnosticsInfoButton()
                            .padding(12)
                    }
                    Spacer(minLength: 72)
                    CrashReportingConsentFooter()
                }
                .frame(maxWidth: contentWidth)
                .padding(32)
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollClipDisabled()
        }
        .background { AppBackground(palette: palette) }
        .tint(palette.accent)
        .accessibilityIdentifier("diagnostics-consent")
    }

    private var contentWidth: CGFloat {
        900
    }

    private var cardPadding: EdgeInsets {
        let inset = PlozzTheme.Spacing.xxxLarge
        return EdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset)
    }
}

private struct CrashReportingConsentPrompt: View {
    let onChoice: (Bool) -> Void

    var body: some View {
        VStack(spacing: 28) {
            PlozzBrandArtwork(.neutral)
                .frame(width: 80, height: 80)
                .accessibilityHidden(true)
                .frame(maxWidth: .infinity)

            VStack(spacing: 16) {
                OnboardingHeader(Text("Help improve Plozz?"))
                Text("Send diagnostics when something goes wrong to help improve reliability and performance.")
                    .font(.body)
            }
            .plozzForeground(.primary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            CrashReportingConsentChoices(onChoice: onChoice)
        }
    }
}

private struct CrashReportingConsentChoices: View {
    let onChoice: (Bool) -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 24) { buttons }
                .fixedSize(horizontal: true, vertical: false)
            VStack(spacing: 16) { buttons }
        }
        .controlSize(.large)
        .focusSection()
    }

    @ViewBuilder private var buttons: some View {
        Button { onChoice(true) } label: {
            Text(SettingsCopy.shareDiagnostics).plozzPageActionLabel()
        }
        .fixedSize(horizontal: false, vertical: true)
        .plozzPageActionButton(role: .primary, size: .regular)
        .accessibilityIdentifier("diagnostics-consent-share")

        Button { onChoice(false) } label: {
            Text("Don't Share").plozzPageActionLabel()
        }
        .fixedSize(horizontal: false, vertical: true)
        .plozzPageActionButton(role: .secondary, size: .regular)
        .accessibilityIdentifier("diagnostics-consent-decline")
    }
}

private struct CrashReportingConsentFooter: View {
    @State private var showingRepository = false
    @ScaledMetric(relativeTo: .body) private var iconSize = 20

    var body: some View {
        Group {
            Button {
                showingRepository = true
            } label: {
                repositoryLabel
            }
        }
        .plozzActionButton(role: .secondary)
        .controlSize(.small)
        .accessibilityIdentifier("diagnostics-consent-repository")
        .plozzSheet(isPresented: $showingRepository) {
            CrashReportingConsentRepositoryView()
        }
    }

    private var repositoryLabel: some View {
        Label {
            Text("GitHub repo")
        } icon: {
            Image("GitHubMark")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: iconSize, height: iconSize)
        }
    }
}

private struct CrashReportingConsentRepositoryView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text(SettingsCopy.automaticDiagnostics)
                    Text(SettingsCopy.automaticDiagnosticsExclusions)
                    Text(SettingsCopy.manualDiagnostics)
                    Text("Scan to open the Plozz GitHub repo.")
                    SettingsQRCode(string: AppLinks.repository.absoluteString, correctionLevel: .low)
                        .frame(width: 240, height: 240)
                        .frame(maxWidth: .infinity)
                    Text(AppLinks.repository.absoluteString)
                        .font(.footnote)
                }
                .padding(32)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Plozz on GitHub")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
#endif
