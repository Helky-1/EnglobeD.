#if canImport(SwiftUI)
import CoreUI
import SwiftUI

/// Why Home has little or nothing to show, when the reason is a SETTING rather
/// than an empty library.
public enum HomeContentNotice: Equatable, Sendable {
    case noServersConfigured
    case allServersSwitchedOff
    case allLibrariesHidden
    case noHomeRows

    var message: LocalizedStringResource {
        switch self {
        case .noServersConfigured:
            return LocalizedStringResource(
                "home.notice.noSource",
                defaultValue: "Connect Stremio or an IPTV playlist in Settings to start watching.",
                comment: "Shown on Home when no media source has been connected."
            )
        case .allServersSwitchedOff:
            return LocalizedStringResource(
                "home.notice.sourcesOff",
                defaultValue: "Every source is switched off for this profile. Turn one back on in Settings.",
                comment: "Shown on Home when the profile has disabled every connected source."
            )
        case .allLibrariesHidden:
            return LocalizedStringResource(
                "home.notice.librariesHidden",
                defaultValue: "Every library is hidden from Home. Turn one back on in Settings.",
                comment: "Shown on Home when the profile has hidden every library from the Home screen."
            )
        case .noHomeRows:
            return LocalizedStringResource(
                "home.notice.noRows",
                defaultValue: "Nothing to show on Home yet. Connect Stremio or IPTV in Settings.",
                comment: "Shown on Home when row customization left nothing visible."
            )
        }
    }

    var primaryActionTitle: LocalizedStringResource {
        switch self {
        case .noServersConfigured, .noHomeRows:
            return LocalizedStringResource(
                "home.notice.connectStremio",
                defaultValue: "Connect Stremio",
                comment: "Primary empty-state action that opens Stremio account sign-in."
            )
        case .allServersSwitchedOff, .allLibrariesHidden:
            return LocalizedStringResource(
                "home.notice.reload",
                defaultValue: "Reload",
                comment: "Button on the Home empty state that re-fetches content."
            )
        }
    }
}

struct HomeContentNoticeView: View {
    let notice: HomeContentNotice
    let onReload: () -> Void
    @Environment(\.onConnectStremioAccount) private var onConnectStremioAccount
    @FocusState private var actionFocused: Bool

    var body: some View {
        VStack(spacing: 22) {
            PlozzEmptyStateView(notice.message)
            Button(notice.primaryActionTitle, action: primaryAction)
                .plozzActionButton(role: .secondary)
                .focused($actionFocused)
                .accessibilityIdentifier("home-empty-primary-action")
        }
        .frame(maxWidth: 900)
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 44)
        .defaultFocus($actionFocused, true)
        .focusSection()
    }

    private func primaryAction() {
        switch notice {
        case .noServersConfigured, .noHomeRows:
            if let onConnectStremioAccount {
                onConnectStremioAccount()
            } else {
                onReload()
            }
        case .allServersSwitchedOff, .allLibrariesHidden:
            onReload()
        }
    }
}
#endif
