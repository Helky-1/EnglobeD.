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
                defaultValue: "Connect an IPTV playlist in Settings › Live TV to start watching.",
                comment: "Shown on Home when no media source has been connected."
            )
        case .allServersSwitchedOff:
            return LocalizedStringResource(
                "home.notice.sourcesOff",
                defaultValue: "Every source is switched off for this profile. Turn one back on in Settings › Live TV.",
                comment: "Shown on Home when the profile has disabled every connected source."
            )
        case .allLibrariesHidden:
            return LocalizedStringResource(
                "home.notice.librariesHidden",
                defaultValue: "Every library is hidden from Home. Turn one back on in Settings.",
                comment: "Shown on Home when the profile has hidden every library from the Home screen."
            )
        case .noHomeRows:
            return "Nothing to show on Home yet. Connect IPTV in Settings › Live TV."
        }
    }
}

struct HomeContentNoticeView: View {
    let notice: HomeContentNotice
    let onReload: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            PlozzEmptyStateView(notice.message)
            Button(
                LocalizedStringResource(
                    "home.notice.reload",
                    defaultValue: "Reload",
                    comment: "Button on the Home empty state that re-fetches content."
                ),
                action: onReload
            )
                .plozzActionButton(role: .secondary)
        }
        .frame(maxWidth: 900)
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 44)
    }
}
#endif