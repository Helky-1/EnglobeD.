import Foundation

/// Résolution HLS live — ordre de la référence (ne pas réordonner) :
/// 1. Proxy personnalisé (`expandCustomTemplate`)
/// 2. Proxys community intégrés (`livePlaylistBases`, course parallèle)
/// 3. Repli selon `TwitchAdProtectionMode` :
///    - `delay` → VOD CDN ~32 s puis Usher + moniteur
///    - `mute` → Usher + moniteur
///    - `off` → Usher seul
public struct TwitchStreamResolver: Sendable {
    private let customTemplate: String?

    public init(customTemplate: String? = nil) {
        self.customTemplate = customTemplate
    }

    public func resolveHLSURL(
        channelLogin: String,
        oauthToken: String? = nil,
        adProtection: TwitchAdProtectionMode = .delay
    ) async throws -> URL {
        try await resolvePlayback(
            channelLogin: channelLogin,
            oauthToken: oauthToken,
            adProtection: adProtection
        ).masterURL
    }

    /// Proxy community d’abord ; si passthrough / indisponible → selon `adProtection`.
    public func resolvePlayback(
        channelLogin: String,
        oauthToken: String? = nil,
        adProtection: TwitchAdProtectionMode = .delay
    ) async throws -> TwitchPlaybackOffer {
        let login = channelLogin.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !login.isEmpty else { throw TwitchError.notFound }

        do {
            let master = try await TwitchAdFreePlaylistResolver.resolveMaster(
                for: login,
                customTemplate: customTemplate
            )
            guard TwitchProxyConfig.isAllowedPlaylistMasterURL(master.url) else {
                throw TwitchError.proxyUnavailable
            }
            let qualities = TwitchHLSMasterParser.parse(body: master.playlistBody, masterURL: master.url)
            return TwitchPlaybackOffer(
                masterURL: master.url,
                qualities: qualities,
                maxVideoHeight: master.maxVideoHeight,
                delivery: .communityProxy,
                httpHeaders: TwitchAdFreePlaylistResolver.streamHeaders
            )
        } catch TwitchError.proxyPassthrough, TwitchError.proxyUnavailable {
            if adProtection.prefersVodDelay,
               let delayed = try? await TwitchLiveVodResolver.resolvePlayback(channelLogin: login) {
                return delayed
            }
            return try await TwitchUsherPlaylist.resolvePlayback(
                channelLogin: login,
                oauthToken: oauthToken
            )
        }
    }
}
