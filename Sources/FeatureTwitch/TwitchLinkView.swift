import CoreUI
import FeatureTwitchCore
import SwiftUI
import TwitchKit

public struct TwitchLinkView: View {
    @Bindable var model: TwitchLinkSessionModel
    var onCancel: (() -> Void)?

    @FocusState private var focused: FocusTarget?
    private enum FocusTarget: Hashable {
        case primary, cancel
    }

    public init(model: TwitchLinkSessionModel, onCancel: (() -> Void)? = nil) {
        self.model = model
        self.onCancel = onCancel
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                phaseBody
                if let onCancel {
                    Button(role: .cancel) {
                        model.cancel()
                        onCancel()
                    } label: {
                        Text("Cancel").frame(maxWidth: .infinity).plozzPageActionLabel()
                    }
                    .plozzPageActionButton(role: .secondary)
                    .focused($focused, equals: .cancel)
                }
            }
            .frame(maxWidth: 900)
            .padding(32)
            .frame(maxWidth: .infinity)
        }
        .background { SettingsPageBackground() }
        .navigationTitle("Twitch")
        .focusSection()
        .defaultFocus($focused, .primary)
        .task(id: autoStartID) {
            if case .disconnected = model.phase {
                model.start()
            }
        }
        #if canImport(UIKit)
        .keepsDisplayAwake(while: model.keepsDisplayAwake)
        #endif
        .onAppear { focused = .primary }
        .onChange(of: model.phase) { _, _ in focused = .primary }
    }

    private var autoStartID: String {
        switch model.phase {
        case .disconnected: return "disconnected"
        default: return "other"
        }
    }

    @ViewBuilder
    private var header: some View {
        switch model.phase {
        case .notConfigured:
            OnboardingHeader(
                Text("Twitch isn’t configured"),
                subtitle: Text("This build has no Twitch Client ID. Ask your maintainer to set TWITCH_CLIENT_ID for sideload builds.")
            )
        case .connected(let name):
            OnboardingHeader(
                Text("Connected to Twitch"),
                subtitle: Text(name.map { "Signed in as \($0)" } ?? "Your Twitch account is linked.")
            )
        default:
            OnboardingHeader(
                Text("Link your Twitch account"),
                subtitle: Text("Scan the QR code or enter the code on your phone. Following and recommendations need a linked account.")
            )
        }
    }

    @ViewBuilder
    private var phaseBody: some View {
        switch model.phase {
        case .notConfigured:
            Text("No actions available until a Client ID is present.")
                .font(.callout)
                .plozzForeground(.secondary)
                .focused($focused, equals: .primary)

        case .disconnected:
            Button {
                model.start()
            } label: {
                Text("Get a code").frame(maxWidth: .infinity).plozzPageActionLabel()
            }
            .plozzPageActionButton(role: .primary)
            .focused($focused, equals: .primary)

        case .requestingCode:
            ProgressView("Requesting a code…")
                .focused($focused, equals: .primary)

        case .codeDisplayed, .awaitingAuthorization:
            if let userCode = model.userCode, let verificationURI = model.verificationURI {
                codePanel(
                    userCode: userCode,
                    verificationURI: verificationURI,
                    waiting: model.phase == .awaitingAuthorization
                )
            } else {
                ProgressView("Preparing code…")
                    .focused($focused, equals: .primary)
            }

        case .connected:
            ProgressView("Opening Twitch…")
                .focused($focused, equals: .primary)

        case .expired:
            VStack(alignment: .leading, spacing: 16) {
                Label("Code expired", systemImage: "clock")
                    .foregroundStyle(.orange)
                Button {
                    model.refreshCode()
                } label: {
                    Text("New code").frame(maxWidth: .infinity).plozzPageActionLabel()
                }
                .plozzPageActionButton(role: .primary)
                .focused($focused, equals: .primary)
            }

        case .networkError(let message):
            VStack(alignment: .leading, spacing: 16) {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                Button {
                    model.refreshCode()
                } label: {
                    Text("Try again").frame(maxWidth: .infinity).plozzPageActionLabel()
                }
                .plozzPageActionButton(role: .primary)
                .focused($focused, equals: .primary)
            }
        }
    }

    @ViewBuilder
    private func codePanel(userCode: String, verificationURI: String, waiting: Bool) -> some View {
        HStack(alignment: .top, spacing: 32) {
            QRCodeView(verificationURI)
                .frame(width: 320, height: 320)
                .padding(16)
                .background(.white, in: RoundedRectangle(cornerRadius: PlozzTheme.Metrics.Radius.control))
                .accessibilityLabel("Twitch verification QR code")

            VStack(alignment: .leading, spacing: 16) {
                Text("Or enter this code at")
                    .font(.callout)
                    .plozzForeground(.secondary)
                Text(verbatim: verificationURI)
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                ConnectionCodeView(userCode, size: 56)
                    .accessibilityLabel("User code \(userCode)")

                if let seconds = model.secondsRemaining {
                    Text("Expires in \(seconds)s")
                        .font(.callout)
                        .plozzForeground(.secondary)
                        .monospacedDigit()
                }

                if waiting {
                    ProgressView("Waiting for confirmation…")
                }

                Button {
                    model.refreshCode()
                } label: {
                    Text("New code").frame(maxWidth: .infinity).plozzPageActionLabel()
                }
                .plozzPageActionButton(role: .secondary)
                .focused($focused, equals: .primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#Preview("Twitch link") {
    NavigationStack {
        TwitchLinkView(model: TwitchLinkSessionModel())
    }
}
