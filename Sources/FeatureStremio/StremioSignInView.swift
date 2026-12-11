import CoreModels
import CoreUI
import FeatureStremioCore
import SwiftUI

public struct StremioSignInView: View {
    @State private var model: StremioAuthViewModel
    @Environment(\.themePalette) private var palette
    @FocusState private var focusedField: Field?
    @Namespace private var focusScope
    private let onCancel: () -> Void
    private let showsCancelButton: Bool

    private enum Field: Hashable {
        case mode, email, password, action, refresh
    }

    public init(
        deviceID: String,
        reconnecting: UserSession? = nil,
        showsCancelButton: Bool = true,
        onAuthenticated: @escaping (UserSession) throws -> Void,
        onCancel: @escaping () -> Void
    ) {
        _model = State(initialValue: StremioAuthViewModel(
            deviceID: deviceID, reconnecting: reconnecting, onAuthenticated: onAuthenticated
        ))
        self.onCancel = onCancel
        self.showsCancelButton = showsCancelButton
    }

    public init(
        model: StremioAuthViewModel,
        showsCancelButton: Bool = true,
        onCancel: @escaping () -> Void
    ) {
        _model = State(initialValue: model)
        self.onCancel = onCancel
        self.showsCancelButton = showsCancelButton
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                OnboardingHeader(
                    Text(model.mode == .qr ? "Sign in with QR code" : "Sign in to Stremio"),
                    subtitle: Text(model.mode == .qr
                        ? "Scan this code in the Stremio app or website. Your addons come with your account."
                        : "Use the email and password for your Stremio account.")
                )

                Picker("Sign-in method", selection: Binding(
                    get: { model.mode },
                    set: { model.selectMode($0) }
                )) {
                    Text("QR code").tag(StremioAuthViewModel.Mode.qr)
                    Text("Email").tag(StremioAuthViewModel.Mode.account)
                }
                .pickerStyle(.segmented)
                .focused($focusedField, equals: .mode)
                .disabled(model.isBusy && model.mode == .account && model.isSigningIn)
                .accessibilityIdentifier("stremio-sign-in-mode")

                if model.mode == .qr {
                    qrContent
                } else {
                    accountContent
                }

                if let issue = model.issue {
                    Label(issue, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("stremio-sign-in-issue")
                }

                if showsCancelButton {
                    Button(role: .cancel) {
                        model.cancel()
                        onCancel()
                    } label: {
                        Text("Cancel").frame(maxWidth: .infinity).plozzPageActionLabel()
                    }
                    .plozzPageActionButton(role: .secondary)
                    .accessibilityIdentifier("stremio-cancel")
                }
            }
            .frame(maxWidth: 840)
            .padding(32)
            .frame(maxWidth: .infinity)
        }
        .environment(\.colorScheme, palette.isLight ? .light : .dark)
        .background { SettingsPageBackground() }
        .settingsSignInFields()
        .navigationTitle("Stremio")
        .focusScope(focusScope)
        .defaultFocus($focusedField, model.mode == .qr ? .refresh : .email)
        .focusSection()
        .onAppear {
            if model.mode == .qr, model.challenge == nil, !model.isBusy {
                model.startLink()
            } else if model.mode == .account {
                focusedField = .email
            }
        }
        .onExitCommand { model.cancel(); onCancel() }
        .onDisappear { model.cancel() }
        #if canImport(UIKit)
        .keepsDisplayAwake(while: model.keepsDisplayAwake)
        #endif
    }

    @ViewBuilder
    private var qrContent: some View {
        if model.isCreatingLink, model.challenge == nil {
            ProgressView("Preparing QR code…")
                .accessibilityIdentifier("stremio-link-progress")
        } else if model.isRecoveringAddons {
            ProgressView("Recovering your addons…")
                .accessibilityIdentifier("stremio-addon-recovery-progress")
        } else if let challenge = model.challenge {
            HStack(alignment: .top, spacing: 32) {
                QRCodeView(challenge.qrPayload)
                    .frame(width: 320, height: 320)
                    .padding(16)
                    .background(.white, in: RoundedRectangle(cornerRadius: PlozzTheme.Metrics.Radius.control))
                    .accessibilityIdentifier("stremio-link-qr")
                    .accessibilityLabel("Stremio sign-in QR code")

                VStack(alignment: .leading, spacing: 16) {
                    Text("Or enter this code")
                        .font(.callout)
                        .plozzForeground(.secondary)
                    ConnectionCodeView(challenge.displayCode, size: 56)
                        .accessibilityIdentifier("stremio-link-code")

                    if model.isWaitingForLink {
                        ProgressView("Waiting for confirmation…")
                            .accessibilityIdentifier("stremio-link-waiting")
                    }

                    Button(action: model.refreshLink) {
                        Text("Generate new code").frame(maxWidth: .infinity).plozzPageActionLabel()
                    }
                    .plozzPageActionButton(role: .secondary)
                    .disabled(model.isRecoveringAddons)
                    .focused($focusedField, equals: .refresh)
                    .accessibilityIdentifier("stremio-link-refresh")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            Button(action: model.startLink) {
                Text("Generate QR code").frame(maxWidth: .infinity).plozzPageActionLabel()
            }
            .plozzPageActionButton(role: .primary)
            .focused($focusedField, equals: .refresh)
            .accessibilityIdentifier("stremio-link-start")
        }
    }

    @ViewBuilder
    private var accountContent: some View {
        SettingsSectionGroup {
            TextField("Email", text: $model.email)
                .textContentType(.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focusedField, equals: .email)
                .disabled(model.isSigningIn)
                .accessibilityIdentifier("stremio-email")
            SecureField("Password", text: $model.password)
                .textContentType(.password)
                .focused($focusedField, equals: .password)
                .disabled(model.isSigningIn)
                .accessibilityIdentifier("stremio-password")
        }
        if model.isSigningIn {
            ProgressView("Signing in…")
                .accessibilityIdentifier("stremio-sign-in-progress")
        } else {
            Button(action: model.signInTapped) {
                Text("Sign In").frame(maxWidth: .infinity).plozzPageActionLabel()
            }
            .plozzPageActionButton(role: .primary)
            .disabled(!model.canSignIn)
            .focused($focusedField, equals: .action)
            .accessibilityIdentifier("stremio-sign-in")
        }
    }
}
