#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreUI
import FeatureAuthCore

/// Englobed login skeleton — IPTV sign-in lives in ``IPTVSignInView``; server flows removed.
public struct AuthView: View {
    private let onCancel: () -> Void
    @FocusState private var focusedBack: Bool

    public init(
        server: MediaServer,
        deviceID: String,
        verificationOnly: Bool = false,
        onAuthenticated: @escaping (UserSession) throws -> Void,
        onCancel: @escaping () -> Void
    ) {
        _ = server
        _ = deviceID
        _ = verificationOnly
        _ = onAuthenticated
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(spacing: 32) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 72))
                .plozzForeground(.secondary)
            Text("Connect a source")
                .font(.title.weight(.bold))
            Text("Use Settings or onboarding to add an IPTV playlist. Other providers are not available yet.")
                .multilineTextAlignment(.center)
                .frame(maxWidth: 720)
                .plozzForeground(.secondary)
            Button("Back", action: onCancel)
                .buttonStyle(.borderedProminent)
                .focused($focusedBack)
        }
        .padding(64)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .defaultFocus($focusedBack, true)
        .task(id: true) {
            focusedBack = true
        }
    }
}

#endif