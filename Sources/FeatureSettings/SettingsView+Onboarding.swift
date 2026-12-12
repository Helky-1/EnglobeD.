import SwiftUI
import CoreUI

/// Settings entry that relaunches Englobed source setup without clearing accounts
/// or IPTV providers. Presentation is owned by the app shell via
/// `\.reviewSourceSetup`.
struct ReviewSourceSetupRow: View {
    @Environment(\.reviewSourceSetup) private var reviewSourceSetup

    var body: some View {
        Button(action: reviewSourceSetup) {
            SettingsRowLabel(
                icon: "list.bullet.clipboard",
                title: "Review setup",
                secondary: { Text("Language, addons, IPTV, and Twitch") }
            )
        }
        .buttonStyle(SettingsFocusButtonStyle(size: .contained))
        .accessibilityIdentifier("settings-review-source-setup")
        .accessibilityHint(Text("Opens the first-time setup screens again"))
    }
}
