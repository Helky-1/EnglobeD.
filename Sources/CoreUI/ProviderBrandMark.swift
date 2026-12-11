#if canImport(SwiftUI)
import SwiftUI
import CoreModels

/// Shared brand mark for a media provider (IPTV and future Stremio/Twitch stubs).
public struct ProviderBrandMark: View {
    private let provider: ProviderKind
    private let size: CGFloat
    private let showsBackground: Bool
    private let mediaShareTransport: MediaShareTransportKind?
    private let siteURL: URL?
    @Environment(\.settingsRowIsFocused) private var rowFocused
    @Environment(\.colorScheme) private var colorScheme

    public init(
        provider: ProviderKind,
        size: CGFloat = 14,
        showsBackground: Bool = true,
        mediaShareTransport: MediaShareTransportKind? = nil,
        siteURL: URL? = nil
    ) {
        self.provider = provider
        self.size = size
        self.showsBackground = showsBackground
        self.mediaShareTransport = mediaShareTransport
        self.siteURL = siteURL
        _ = mediaShareTransport // Retained for call-site stability; unused in Englobed.
    }

    private var tint: Color {
        guard rowFocused else { return Self.brandTint(provider) }
        return Self.focusedBrandTint(provider, colorScheme: colorScheme)
    }

    private var badgeBackground: Color { tint.opacity(0.18) }

    private var systemSymbolName: String {
        switch provider {
        case .iptv: "antenna.radiowaves.left.and.right"
        case .stremio: "play.rectangle.on.rectangle"
        case .twitch: "video.fill"
        }
    }

    public var body: some View {
        #if canImport(UIKit)
        if provider == .iptv, let siteURL {
            ProviderSiteIcon(url: siteURL, size: size) { brandMark }
        } else {
            brandMark
        }
        #else
        brandMark
        #endif
    }

    private var brandMark: some View {
        ZStack {
            if showsBackground {
                Circle().fill(badgeBackground)
            }
            Image(systemName: systemSymbolName)
                .resizable()
                .scaledToFit()
                .padding(size * (showsBackground ? 0.33 : 0.23))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
    }

    public static func brandTint(_ provider: ProviderKind) -> Color {
        switch provider {
        case .iptv:
            return Color(red: 0xF0 / 255, green: 0x63 / 255, blue: 0x74 / 255)
        case .stremio:
            return Color(red: 0.53, green: 0.38, blue: 0.95)
        case .twitch:
            return Color(red: 0.58, green: 0.35, blue: 0.93)
        }
    }

    private static func focusedBrandTint(_ provider: ProviderKind, colorScheme: ColorScheme) -> Color {
        if colorScheme == .dark {
            switch provider {
            case .iptv: return Color(red: 0xB8 / 255, green: 0x31 / 255, blue: 0x47 / 255)
            case .stremio: return Color(red: 0.38, green: 0.25, blue: 0.78)
            case .twitch: return Color(red: 0.45, green: 0.28, blue: 0.78)
            }
        }
        switch provider {
        case .iptv: return Color(red: 0xFF / 255, green: 0x8F / 255, blue: 0x9F / 255)
        case .stremio: return Color(red: 0.65, green: 0.52, blue: 0.98)
        case .twitch: return Color(red: 0.72, green: 0.55, blue: 0.98)
        }
    }
}
#endif