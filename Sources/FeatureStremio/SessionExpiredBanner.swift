import CoreUI
import SwiftUI

public struct SessionExpiredBanner: View {
    let message: LocalizedStringResource
    let onReconnect: () -> Void

    public init(
        message: LocalizedStringResource = "Your Stremio session expired. Sign in again to continue.",
        onReconnect: @escaping () -> Void
    ) {
        self.message = message
        self.onReconnect = onReconnect
    }

    public var body: some View {
        SettingsSectionGroup {
            VStack(alignment: .leading, spacing: 12) {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Button("Sign In Again", action: onReconnect)
                    .buttonStyle(SettingsFormButtonStyle())
                    .accessibilityIdentifier("stremio-session-expired-reconnect")
            }
        }
    }
}