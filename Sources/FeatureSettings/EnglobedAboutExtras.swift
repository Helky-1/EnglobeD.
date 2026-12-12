#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreUI

/// Englobed-specific About extras: derivative notice, third-party licences, diagnostics.
/// tvOS has no general pasteboard — diagnostics are revealed in-place (no secrets).
struct EnglobedAboutExtras: View {
    let version: String
    let build: String

    @State private var showsDiagnostics = false
    @Environment(\.themePalette) private var palette

    // Machine-readable diagnostics — not UI copy for translation.
    private var diagnosticsText: String {  // l10n:content
        """
        Englobed \(version) (build \(build))
        tvOS \(ProcessInfo.processInfo.operatingSystemVersionString)
        Bundle \(Bundle.main.bundleIdentifier ?? "unknown")
        """
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Englobed")
                .font(.title2.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            Text(
                "Native Apple TV client for Stremio, IPTV, and Twitch. No media is bundled — you bring your own accounts, addons, and playlists.",
                comment: "Short About description of Englobed."
            )
            .font(.callout)
            .foregroundStyle(palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)

            Text(
                "Derived from Plozz (Brandon Moore), GPL-3.0.",
                comment: "Required provenance line on the About screen."
            )
            .font(.footnote)
            .foregroundStyle(palette.secondaryText)

            Text(
                "Skip markers: community data from IntroDB (introdb.app). Metadata artwork may use TMDB.",
                comment: "About credit for IntroDB next to the TMDB mention."
            )
            .font(.footnote)
            .foregroundStyle(palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)

            Link(
                "Source code on GitHub",
                destination: AppLinks.repository
            )
            .buttonStyle(.bordered)

            NavigationLink {
                EnglobedThirdPartyLicensesView()
            } label: {
                SettingsRowLabel(icon: "doc.plaintext", title: "Third-party licences")
            }
            .buttonStyle(SettingsFocusButtonStyle())

            Button {
                showsDiagnostics.toggle()
            } label: {
                Label(
                    showsDiagnostics ? "Hide diagnostic information" : "Show diagnostic information",
                    systemImage: showsDiagnostics ? "chevron.up" : "doc.text.magnifyingglass"
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(SettingsFocusButtonStyle())
            .accessibilityHint(Text("Shows version and build details without secrets."))

            if showsDiagnostics {
                Text(verbatim: diagnosticsText)
                    .font(.caption.monospaced())
                    .foregroundStyle(palette.secondaryText)
                    .accessibilityLabel(Text("Diagnostic information"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct EnglobedThirdPartyLicensesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                license(
                    "AetherEngine",
                    body: "LGPL-3.0. Media playback engine. See NOTICE.md and the AetherEngine package licence."
                )
                license(
                    "FFmpeg",
                    body: "LGPL-2.1+. Demuxing and related codecs via the AetherEngine / FFmpegBuild stack. See NOTICE.md."
                )
                license(
                    "Other Swift packages",
                    body: "Additional open-source packages are listed in Package.swift and NOTICE.md. Englobed itself is GPL-3.0 with LICENSE-EXCEPTION.md."
                )
                Link("Open NOTICE.md on GitHub", destination: AppLinks.notice)
                    .buttonStyle(.bordered)
            }
            .padding(32)
            .frame(maxWidth: 900, alignment: .leading)
        }
        .navigationTitle("Third-party licences")
        .background { SettingsPageBackground() }
    }

    private func license(_ title: String, body: String) -> some View {  // l10n:content — third-party license title/body, deliberately English
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: title).font(.headline)
            Text(verbatim: body)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
#endif
