#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreUI
import FeatureAuthCore
import ProviderSilo

private enum SiloSignInFocus: Hashable {
    case profile(String), retry, cancel
}

public struct SiloSignInView: View {
    @State private var model: SiloAuthViewModel
    @FocusState private var focused: SiloSignInFocus?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.themePalette) private var palette
    private let server: MediaServer
    private let onCancel: () -> Void
    private let showsCancelButton: Bool

    public init(server: MediaServer, deviceID: String, verificationOnly: Bool = false,
                showsCancelButton: Bool = true,
                onAuthenticated: @escaping (UserSession) throws -> Void, onCancel: @escaping () -> Void) {
        self.init(viewModel: SiloAuthViewModel(server: server, deviceID: deviceID,
                                             verificationOnly: verificationOnly, onAuthenticated: onAuthenticated),
                  server: server, showsCancelButton: showsCancelButton, onCancel: onCancel)
    }

    public init(viewModel: SiloAuthViewModel, server: MediaServer,
                showsCancelButton: Bool = true, onCancel: @escaping () -> Void) {
        _model = State(initialValue: viewModel)
        self.server = server
        self.onCancel = onCancel
        self.showsCancelButton = showsCancelButton
    }

    public var body: some View {
        screen
            .tint(palette.accent)
            .task { if model.phase == .idle { model.start() } }
            .onChange(of: model.phase) { _, _ in focused = preferredFocus }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { model.checkPairingExpiry() }
            }
            .onDisappear { model.cancel() }
    }

    @ViewBuilder
    private var screen: some View {
        if case let .pin(profile) = model.phase {
            SiloProfilePINView(
                name: profile.name, error: model.pinError, isSubmitting: model.checkingPIN,
                submit: { model.submitPIN($0, for: profile) }, cancel: model.chooseAnotherProfile
            )
            .id(profile.id)
        } else {
            layout
                .defaultFocus($focused, preferredFocus)
                .onExitCommand(perform: cancel)
        }
    }

    @ViewBuilder
    private var layout: some View {
        VStack(spacing: 24) {
            header
            content
                .frame(maxWidth: isPairing ? 1500 : 900, maxHeight: .infinity)
            cancelButton
        }
        .padding(.horizontal, 60)
        .padding(.top, 60)
        .padding(.bottom, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        VStack(spacing: 14) {
            if !isChoosingProfile {
                ProviderBrandMark(provider: .silo, size: 80)
            }
            OnboardingHeader(
                Text(title),
                subtitle: isChoosingProfile ? Text("Choose your user on \(server.name).") : nil
            )
        }
    }

    private var cancelButton: some View {
        Button(role: .cancel, action: cancel) {
            Text("Cancel").frame(minWidth: 200)
        }
        .buttonStyle(.bordered)
        .focused($focused, equals: .cancel)
    }

    private var title: LocalizedStringResource {
        switch model.phase {
        case .profiles: "Choose your Silo profile"
        case .pairing: "Connect to Silo"
        case .expired: "Your code has expired"
        case .error: "Let's get you connected"
        default: "Connect to Silo"
        }
    }

    private var isChoosingProfile: Bool {
        if case .profiles = model.phase { return true }
        return false
    }

    private var isPairing: Bool {
        if case .pairing = model.phase { return true }
        return false
    }

    private var preferredFocus: SiloSignInFocus? {
        switch model.phase {
        case let .profiles(profiles): profiles.first.map { .profile($0.id) } ?? .cancel
        case .pin: nil
        case .error, .expired: .retry
        default: .cancel
        }
    }

    private func cancel() {
        model.cancel()
        onCancel()
    }

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .idle, .loading:
            ProgressView(model.operation.message)
                .padding(.vertical, 44)
        case let .pairing(code, match, url, expiresAt):
            SiloPairingCard(code: code, match: match, approvalURL: url,
                            verificationURL: model.verificationURL, expiresAt: expiresAt,
                            lifetime: model.codeLifetime)
        case let .profiles(profiles):
            SiloProfileChoices(profiles: profiles, focused: $focused, select: model.select)
        case .pin:
            EmptyView() // The keypad owns the entire screen, outside the setup page.
        case .expired:
            VStack(spacing: 20) {
                Image(systemName: "clock.arrow.circlepath").font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text("Get a new code to continue. No server has been added.")
                    .multilineTextAlignment(.center)
                Button {
                    model.start()
                } label: {
                    Text("Get a new code")
                        .plozzPageActionLabel()
                }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(palette.onAccent)
                    .focused($focused, equals: .retry)
            }
        case let .error(message):
            VStack(spacing: 20) {
                Text(message).multilineTextAlignment(.center)
                Button {
                    model.retry()
                } label: {
                    Text("Try Again")
                        .plozzPageActionLabel()
                }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(palette.onAccent)
                    .focused($focused, equals: .retry)
            }
        }
    }
}

struct SiloProfilePINView: View {
    let name: String
    let error: LocalizedStringResource?
    let isSubmitting: Bool
    let submit: (String) -> Void
    let cancel: () -> Void
    @Environment(\.themePalette) private var palette

    var body: some View {
        PINEntryScaffold(
            title: "Enter your Silo PIN", name: Text(verbatim: name), showsLock: true,
            errorMessage: error, isSubmitting: isSubmitting, onSubmit: submit, onCancel: cancel
        ) {
            ServerUserAvatar(provider: .silo, name: name, size: PINLayout.badgeSize)
        }
        .tint(palette.accent)
    }
}

private struct SiloPairingCard: View {
    let code: String
    let match: String
    let approvalURL: URL
    let verificationURL: URL?
    let expiresAt: Date
    let lifetime: TimeInterval
    @Environment(\.openURL) private var openURL
    @Environment(\.themePalette) private var palette
    @State private var browserFailed = false
    @State private var showsAnotherDevice = false

    var body: some View {
        VStack(spacing: 24) {
            HStack(alignment: .top, spacing: 64) {
                SiloPairingQRCode(url: approvalURL, size: 400)
                    .frame(maxWidth: .infinity)
                SiloPairingInstructions(
                    code: code, verificationURL: verificationURL, expiresAt: expiresAt, lifetime: lifetime
                ) {
                    SiloMatchPhrase(match: code)
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: PlozzTheme.Metrics.mediumCardCornerRadius)
                        .fill(palette.cardSurface)
                        .overlay {
                            RoundedRectangle(cornerRadius: PlozzTheme.Metrics.mediumCardCornerRadius)
                                .strokeBorder(palette.cardBorder.opacity(0.45), lineWidth: 1)
                        }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: approvalURL) { _, _ in browserFailed = false }
    }
}

private struct SiloPairingQRCode: View {
    let url: URL
    let size: CGFloat

    var body: some View {
        VStack(spacing: 28) {
            Text("Scan with your phone").font(.title3.bold())
            BrandQRCodeView(payload: url.absoluteString, size: size)
                .accessibilityLabel("Scan to approve Plozz")
        }
    }
}

private struct SiloPairingInstructions<Footer: View>: View {
    let code: String
    let verificationURL: URL?
    let expiresAt: Date
    let lifetime: TimeInterval
    @ViewBuilder var footer: () -> Footer
    @Environment(\.themePalette) private var palette

    var body: some View {
        VStack(spacing: 24) {
            if let verificationURL {
                Text("Or enter a code at")
                    .font(.title3.bold())
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: Self.displayAddress(verificationURL))
                    .font(.system(size: 40, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 24) {
                ConnectionCodeView(code, size: codeSize)
                    .accessibilityLabel("Sign-in code: \(code)")
                LinkCodeExpiryCountdown(expiresAt: expiresAt, lifetime: lifetime, size: 88, showsMinutes: true)
            }
            .fixedSize(horizontal: false, vertical: true)
            footer()
        }
    }

    private var codeSize: CGFloat? {
        64
    }

    private static func displayAddress(_ url: URL) -> String {
        let address = url.absoluteString
        guard let scheme = url.scheme, ["http", "https"].contains(scheme.lowercased()) else { return address }
        return String(address.dropFirst(scheme.count + 3))
    }
}

private struct SiloMatchPhrase: View {
    let match: String
    var body: some View {
        Label {
            Text("Before approving, check that Silo shows \(Text(verbatim: match).bold()).")
        } icon: {
            Image(systemName: "checkmark.shield")
        }
        .font(.callout)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct SiloProfileChoices: View {
    let profiles: [SiloProfile]
    let focused: FocusState<SiloSignInFocus?>.Binding
    let select: (SiloProfile) -> Void
    var body: some View {
        PlozzScrollCard {
            ScrollView { rows.padding(.horizontal, 40).padding(.vertical, 28) }
        }
        .frame(maxWidth: 900)
    }

    private var rows: some View {
        VStack(spacing: 14) {
            ForEach(profiles) { profile in
                Button { select(profile) } label: {
                    ServerUserRow(provider: .silo, name: profile.name, requiresPIN: profile.has_pin)
                }
                .buttonStyle(SettingsFocusButtonStyle())
                .focused(focused, equals: .profile(profile.id))
                .accessibilityLabel(Text(profile.name))
                .accessibilityValue(profile.has_pin ? Text("PIN required") : Text(verbatim: ""))
                .accessibilityIdentifier("silo-profile-\(profile.id)")
            }
        }
    }
}
#endif
