import CoreUI
import SwiftUI

public struct SessionExpiredBanner: View {
    let message: LocalizedStringResource
    let onReconnect: () -> Void

    public init(
        message: LocalizedStringResource = LocalizedStringResource(
            "stremio.error.sessionExpired",
            defaultValue: "Your Stremio session expired. Sign in again to continue.",
            comment: "Non-blocking banner when the Stremio authKey is rejected."
        ),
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
                Button(Self.reconnectTitle, action: onReconnect)
                    .buttonStyle(SettingsFormButtonStyle())
                    .accessibilityIdentifier("stremio-session-expired-reconnect")
            }
        }
    }

    private static let reconnectTitle = LocalizedStringResource(
        "stremio.sessionExpired.reconnect",
        defaultValue: "Sign In Again",
        comment: "Banner button that reopens Stremio sign-in after session expiry."
    )
}
