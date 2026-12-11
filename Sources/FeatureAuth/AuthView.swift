#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import CoreUI
import FeatureAuthCore

/// Placeholder until server sign-in is reintroduced.
public struct AuthView: View {
    private let server: MediaServer
    private let onCancel: () -> Void

    public init(
        server: MediaServer,
        deviceID: String,
        verificationOnly: Bool = false,
        onAuthenticated: @escaping (UserSession) throws -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.server = server
        self.onCancel = onCancel
        _ = deviceID
        _ = verificationOnly
        _ = onAuthenticated
    }

    public var body: some View {
        VStack(spacing: 24) {
            Text("Sign-in unavailable")
                .font(.title2.bold())
            Text("Connecting to \(server.name) is not available in this build.")
                .multilineTextAlignment(.center)
                .plozzForeground(.secondary)
            Button("Back", action: onCancel)
                .buttonStyle(.bordered)
        }
        .padding(48)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#endif