import CoreUI
import FeatureTwitchCore
import SwiftUI
import TwitchKit

public struct TwitchSettingsView: View {
    @Bindable var settingsModel: TwitchSettingsModel
    var linkedDisplayName: String?
    var isLinked: Bool
    var onLink: () -> Void
    var onUnlink: () -> Void

    @State private var proxyDiagnostics: [TwitchProxyHostDiagnostic] = []
    @State private var confirmUnlink = false
    @State private var diagnosticsToken = UUID()
    @State private var resetFailuresToken: UUID?
    @FocusState private var focused: FocusID?

    private enum FocusID: Hashable {
        case account, adProtection, proxyField, clearProxy, resetFailures
        case quality, chatDefault, audioDefault
    }

    public init(
        settingsModel: TwitchSettingsModel,
        linkedDisplayName: String?,
        isLinked: Bool,
        onLink: @escaping () -> Void,
        onUnlink: @escaping () -> Void
    ) {
        self.settingsModel = settingsModel
        self.linkedDisplayName = linkedDisplayName
        self.isLinked = isLinked
        self.onLink = onLink
        self.onUnlink = onUnlink
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                accountSection
                adProtectionSection
                customProxySection
                proxyStatusSection
                playbackSection
                infoNote
            }
            .padding(.horizontal, PlozzTheme.Metrics.screenPadding)
            .padding(.vertical, 24)
        }
        .navigationTitle("Twitch")
        .background { SettingsPageBackground() }
        .task(id: diagnosticsToken) { await reloadDiagnostics() }
        .task(id: resetFailuresToken) {
            guard resetFailuresToken != nil else { return }
            await TwitchProxyConfig.resetProxyHealth()
            diagnosticsToken = UUID()
        }
        .defaultFocus($focused, .account)
        .confirmationDialog("Disconnect Twitch?", isPresented: $confirmUnlink, titleVisibility: .visible) {
            Button("Disconnect", role: .destructive, action: onUnlink)
            Button("Cancel", role: .cancel) {}
        }
    }

    private var accountSection: some View {
        section("Account") {
            if isLinked {
                Text(linkedDisplayName.map { "Connected as \($0)" } ?? "Connected")
                    .font(.body)
                Button("Disconnect") { confirmUnlink = true }
                    .focused($focused, equals: .account)
            } else {
                Text("Not connected")
                    .font(.body)
                    .plozzForeground(.secondary)
                Button("Link Twitch account", action: onLink)
                    .focused($focused, equals: .account)
            }
        }
    }

    private var adProtectionSection: some View {
        section("Ad protection") {
            Picker(
                "Ad protection",
                selection: Binding(
                    get: { settingsModel.settings.adProtection },
                    set: { settingsModel.settings.adProtection = $0 }
                )
            ) {
                Text("Delay (~32 s)").tag(TwitchAdProtectionMode.delay)
                Text("Mute during ads").tag(TwitchAdProtectionMode.mute)
                Text("Off").tag(TwitchAdProtectionMode.off)
            }
            .focused($focused, equals: .adProtection)

            Text(adProtectionNote)
                .font(.caption)
                .plozzForeground(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var adProtectionNote: LocalizedStringKey {
        switch settingsModel.settings.adProtection {
        case .delay:
            return "Tries community proxies, then a ~32 s delayed playlist before Usher. Ads are less likely; live edge is delayed."
        case .mute:
            return "Tries community proxies, then live Usher. Detected ads mute playback and show a full-screen cover."
        case .off:
            return "Tries community proxies, then Usher with no ad monitor. Ads may play normally."
        }
    }

    private var customProxySection: some View {
        let validation = TwitchCustomProxyValidation.validate(settingsModel.settings.customProxyTemplate)
        return section("Custom proxy") {
            TextField(
                "https://proxy.example/live/$channel",
                text: Binding(
                    get: { settingsModel.settings.customProxyTemplate },
                    set: { settingsModel.settings.customProxyTemplate = $0 }
                )
            )
            .focused($focused, equals: .proxyField)

            Group {
                switch validation {
                case .empty:
                    Text("Optional. Use $channel, {channel}, or [channel].")
                        .plozzForeground(.secondary)
                case .valid:
                    Text("Template looks valid.")
                        .foregroundStyle(.green)
                case .invalid(.notHTTPS):
                    Text("Proxy URL must use https.")
                        .foregroundStyle(.orange)
                case .invalid(.missingHost):
                    Text("Proxy URL needs a host.")
                        .foregroundStyle(.orange)
                case .invalid(.twitchHost):
                    Text("Host can’t be a Twitch CDN host.")
                        .foregroundStyle(.orange)
                case .invalid(.unexpandable):
                    Text("Couldn’t expand this template.")
                        .foregroundStyle(.orange)
                }
            }
            .font(.caption)

            Button("Clear") {
                settingsModel.settings.customProxyTemplate = ""
            }
            .focused($focused, equals: .clearProxy)
        }
    }

    private var proxyStatusSection: some View {
        section("Proxy status") {
            if proxyDiagnostics.isEmpty {
                Text("No proxy diagnostics yet.")
                    .font(.callout)
                    .plozzForeground(.secondary)
            } else {
                ForEach(proxyDiagnostics, id: \.host) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.host)
                            .font(.callout.weight(.semibold))
                        Text(statusText(item))
                            .font(.caption)
                            .plozzForeground(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            Button("Reset failures") {
                resetFailuresToken = UUID()
            }
            .focused($focused, equals: .resetFailures)
        }
    }

    private var playbackSection: some View {
        section("Playback") {
            Picker(
                "Default quality",
                selection: Binding(
                    get: { settingsModel.settings.defaultQuality },
                    set: { settingsModel.settings.defaultQuality = $0 }
                )
            ) {
                Text("Auto").tag(TwitchQualityPreference.auto.storageValue)
                Text("Source").tag(TwitchQualityPreference.max.storageValue)
                Text("1440p").tag(TwitchQualityPreference.height(1440).storageValue)
                Text("1080p").tag(TwitchQualityPreference.height(1080).storageValue)
                Text("720p").tag(TwitchQualityPreference.height(720).storageValue)
                Text("480p").tag(TwitchQualityPreference.height(480).storageValue)
                Text("360p").tag(TwitchQualityPreference.height(360).storageValue)
                Text("160p").tag(TwitchQualityPreference.height(160).storageValue)
            }
            .focused($focused, equals: .quality)

            Toggle(
                "Chat enabled by default",
                isOn: Binding(
                    get: { settingsModel.settings.chatEnabledByDefault },
                    set: { settingsModel.settings.chatEnabledByDefault = $0 }
                )
            )
            .focused($focused, equals: .chatDefault)

            Toggle(
                "Audio only by default",
                isOn: Binding(
                    get: { settingsModel.settings.audioOnlyByDefault },
                    set: { settingsModel.settings.audioOnlyByDefault = $0 }
                )
            )
            .focused($focused, equals: .audioDefault)
        }
    }

    private var infoNote: some View {
        Text("Community playlist proxies are third-party services: they see the channels you open. No Twitch token is sent to them.")
            .font(.caption)
            .plozzForeground(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title3.weight(.semibold))
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
        .focusSection()
    }

    private func statusText(_ item: TwitchProxyHostDiagnostic) -> String {
        var parts: [String] = []
        switch item.status {
        case .recentlyValid(let at):
            parts.append("OK · last success \(at.formatted())")
        case .failedUntil(let until):
            parts.append("Failed until \(until.formatted())")
        case .unknown:
            parts.append("Unknown")
        }
        if let height = item.lastMaxVideoHeight {
            parts.append("max \(height)p")
        }
        if let latency = item.lastLatencySeconds {
            parts.append(String(format: "%.2fs", latency))
        }
        return parts.joined(separator: " · ")
    }

    private func reloadDiagnostics() async {
        proxyDiagnostics = await TwitchProxyDiagnostics.builtinHosts()
    }
}

#Preview("Twitch settings") {
    NavigationStack {
        TwitchSettingsView(
            settingsModel: TwitchSettingsModel(),
            linkedDisplayName: "Demo",
            isLinked: true,
            onLink: {},
            onUnlink: {}
        )
    }
}
