import CoreModels
import CoreUI
import SwiftUI
import UIKit

public struct PlaybackAdvancedSettingsView: View {
    @Bindable var model: ExternalPlayerSettingsModel
    @State private var showsExternalPlayer = false

    public init(model: ExternalPlayerSettingsModel = .shared) {
        self.model = model
    }

    public var body: some View {
        SettingsSplitLayout(title: "Advanced", rows: Self.rows(model: model))
    }

    static func rows(model: ExternalPlayerSettingsModel = .shared) -> [SettingsSplitRow] {
        ExternalPlayerSettingsRows.advanced(model: model)
    }
}

struct ExternalPlayerSettingsRows {
    static func advanced(model: ExternalPlayerSettingsModel = .shared) -> [SettingsSplitRow] {
        [
            .page(id: "external-player", title: "External player") {
                external(model: model)
            }
        ]
    }

    static func external(
        model: ExternalPlayerSettingsModel, installedPlayers: Set<ExternalPlayer>? = nil
    ) -> [SettingsSplitRow] {
        [
                    SettingsSplitRow(id: "default-player", title: "Default player") {
                        ExternalPlayerConfiguration(model: model, installedPlayers: installedPlayers)
                    }.groupedContent(),
                    SettingsSplitRow(id: "external-player-help", title: "About external playback") {
                        ExternalPlayerHelp()
                    }.page(),
                    SettingsSplitRow(id: "custom-player", title: "Custom player") {
                        CustomExternalPlayerControls(model: model)
                    }.page()
        ]
    }
}

public struct ExternalPlayerSettingsView: View {
    @Bindable var model: ExternalPlayerSettingsModel
    private let custom: Bool
    @State private var showsAbout = false
    @State private var showsCustomPlayer = false

    public init(model: ExternalPlayerSettingsModel = .shared, custom: Bool = false) {
        self.model = model
        self.custom = custom
    }

    public var body: some View {
        if custom { customContent }
        else { root }
    }

    private var root: some View {
        SettingsSplitLayout(title: "External player", rows: ExternalPlayerSettingsRows.external(model: model))
    }

    private var customContent: some View {
        SettingsFormLayout(
            title: Text("Custom player"),
            rows: [SettingsSplitRow(id: "custom-player", title: "Custom player") {
                CustomExternalPlayerControls(model: model)
            }], showsBack: true
        )
    }
}

private struct ExternalPlayerConfiguration: View {
    @Bindable var model: ExternalPlayerSettingsModel
    let installedPlayers: Set<ExternalPlayer>?
    @FocusState private var focusedPlayer: ExternalPlayer?

    private var previewPlayer: ExternalPlayer { focusedPlayer ?? model.settings.player }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsFormMetrics.sectionSpacing) {
            SettingsControlGroup {
                ExternalPlayerChoices(model: model, installedPlayers: installedPlayers, focus: $focusedPlayer)
            }
            if previewPlayer != .builtIn {
                SettingsFormGroup(title: Text("\(previewPlayer.name) limitations")) {
                    ExternalPlayerSupportSummary(player: previewPlayer)
                }
                .accessibilityIdentifier("external-player-support-section")
            }
        }
    }
}

private struct ExternalPlayerChoices: View {
    @Environment(\.scenePhase) private var scenePhase
    @Bindable var model: ExternalPlayerSettingsModel
    let installedPlayers: Set<ExternalPlayer>?
    let focus: FocusState<ExternalPlayer?>.Binding
    @State private var installed: Set<ExternalPlayer> = [.builtIn]

    private var choices: [ExternalPlayer] {
        var result = ExternalPlayer.supported
        if !model.settings.customURLTemplate.isEmpty { result.append(.custom) }
        if !result.contains(model.settings.player) { result.append(model.settings.player) }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Applies to everyone on this device.")
                .settingsHelperText()
            SettingsControlRows {
                ForEach(choices, id: \.self) { player in
                    SettingsCheckableRow(
                        title: title(player),
                        isChecked: model.settings.player == player
                    ) {
                        model.settings.player = player
                    }
                    .disabled(!isAvailable(player))
                    .focused(focus, equals: player)
                    .accessibilityIdentifier("external-player-\(player.rawValue)")
                }
            }
            if let error = model.error { Text(error.message).settingsHelperText() }
        }
        .task { refreshInstalledPlayers() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshInstalledPlayers() }
        }
    }

    private func isAvailable(_ player: ExternalPlayer) -> Bool {
        if let installedPlayers { return player == .custom || installedPlayers.contains(player) }
        return player == .custom || installed.contains(player)
    }

    private func title(_ player: ExternalPlayer) -> Text {
        if player == .custom { return Text("Custom player") }
        if isAvailable(player) { return Text(verbatim: player.name) }
        return Text("\(player.name) (not installed)")
    }

    private func refreshInstalledPlayers() {
        installed = Set(ExternalPlayer.supported.filter {
            guard let scheme = $0.scheme, let url = URL(string: scheme + "://") else { return $0 == .builtIn }
            return UIApplication.shared.canOpenURL(url)
        })
    }
}

private struct ExternalPlayerSupportSummary: View {
    let player: ExternalPlayer

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if player == .nativePlayer || player == .infuse {
                Text("Live TV and non-WebDAV network shares play in Plozz.")
                Text("Some WebDAV passwords, extra login headers and pinned certificates also require Plozz.")
            } else if player == .vlc {
                Text("Live TV, SMB, NFS, SFTP, FTPS and unsupported share logins play in Plozz.")
            } else if player == .custom {
                Text("Live TV, non-WebDAV network shares and links needing passwords play in Plozz.")
            }
            if player == .vlc || player == .custom {
                Text("Watch progress isn't returned to Plozz.")
            }
        }
        .settingsHelperText()
        .accessibilityIdentifier("external-player-support")
    }
}

private struct ExternalPlayerHelp: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Compatible library videos open in the selected app, including server-converted streams. Unsupported sources and Live TV play in Plozz.")
            Text("Playable links may include server access tokens or network-share passwords. Only choose an app you trust.")
            Text("Native Player and Infuse 8.4.7 or later can return progress when their player closes. Plozz's controls, skip markers, and autoplay aren't available in another app.")
            Text("This choice stays on this device. Watch progress still belongs to the active viewer.")
        }
        .settingsHelperText()
    }
}

private struct CustomExternalPlayerControls: View {
    @Bindable var model: ExternalPlayerSettingsModel
    @State private var template = ""
    @State private var error: ExternalPlayerError?
    @State private var saved = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Use {url} for the encoded video link. Custom players don't receive resume positions or return progress.")
                .settingsHelperText()
            SettingsInputRow("Player URL template") {
                TextField("Player URL template", text: $template, prompt: Text(verbatim: "myplayer://play?url={url}"))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("external-player-custom-template")
            }
            .settingsSearchAnchor("external-template")
            Text("Don't include passwords or access tokens in this template.")
                .settingsHelperText()
            if let error { Text(error.message).foregroundStyle(.red) }
            if saved { Text("Custom player selected").settingsHelperText() }
            Button {
                do {
                    try ExternalPlayerURL.validateCustomTemplate(template)
                    model.settings = .init(player: .custom, customURLTemplate: template)
                    error = nil
                    saved = true
                } catch let failure as ExternalPlayerError {
                    error = failure
                } catch {
                    self.error = .invalidTemplate
                }
            } label: {
                Text("Save and use custom player").settingsControlTarget()
            }
            .accessibilityIdentifier("external-player-custom-save")
        }
        .onAppear { template = model.settings.customURLTemplate }
        .onChange(of: template) { _, _ in saved = false }
    }
}
