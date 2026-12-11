import CoreModels
import CoreUI
import SwiftUI

public struct StremioSignInView: View {
    @State private var model: StremioAuthViewModel
    @Environment(\.themePalette) private var palette
    @FocusState private var focusedField: Field?
    @Namespace private var focusScope
    private let onCancel: () -> Void
    private let showsCancelButton: Bool

    private enum Field: Hashable {
        case email, password, action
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

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                OnboardingHeader(Text("Sign in to Stremio"))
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
                if let issue = model.issue {
                    Label(issue, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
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
        .defaultFocus($focusedField, .email)
        .focusSection()
        .onAppear { focusedField = .email }
        .onExitCommand { model.cancel(); onCancel() }
        .onDisappear { model.cancel() }
        #if canImport(UIKit)
        .keepsDisplayAwake(while: model.isSigningIn)
        #endif
    }
}