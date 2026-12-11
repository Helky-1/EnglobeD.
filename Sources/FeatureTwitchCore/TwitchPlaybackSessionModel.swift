import Foundation
import Observation
import TwitchKit

@MainActor
@Observable
public final class TwitchPlaybackSessionModel {
    public enum Phase: Equatable, Sendable {
        case idle
        case resolving(step: String)
        case ready
        case failed(TwitchErrorPresentation)
        case ended(message: String)
    }

    public let stream: TwitchStreamCardModel
    public private(set) var phase: Phase = .idle
    public private(set) var offer: TwitchPlaybackOffer?
    public private(set) var selectedQualityID: String?
    public private(set) var playbackURL: URL?
    public private(set) var httpHeaders: [String: String] = [:]
    public private(set) var isAudioOnly = false
    public private(set) var chatVisible: Bool
    public private(set) var adBlock = TwitchAdBlockState.clear
    public private(set) var previousVideoQualityID: String?

    public static let resolveTimeoutNanoseconds: UInt64 = 12_000_000_000

    private let client: any TwitchBrowsingClient
    private var settings: TwitchSettings
    private var forceUsher = false
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var resolveTask: Task<Void, Never>?
    @ObservationIgnored private var adMonitorTask: Task<Void, Never>?

    public init(
        stream: TwitchStreamCardModel,
        settings: TwitchSettings = .default,
        client: any TwitchBrowsingClient = LiveTwitchBrowsingClient()
    ) {
        self.stream = stream
        self.settings = settings
        self.client = client
        self.chatVisible = settings.chatEnabledByDefault
        self.isAudioOnly = settings.audioOnlyByDefault
    }

    public var isPlayerAudible: Bool { !adBlock.shouldMutePlayer }

    public var menuQualities: [TwitchStreamQuality] {
        offer?.menuQualities.filter { !$0.isAudioOnly } ?? [TwitchStreamQuality.auto]
    }

    public func start() {
        forceUsher = false
        resolve(adProtection: settings.adProtection)
    }

    public func retry() {
        resolve(adProtection: settings.adProtection)
    }

    public func useUsherDirect() {
        forceUsher = true
        resolve(adProtection: .off)
    }

    public func cancel() {
        generation = UUID()
        resolveTask?.cancel()
        resolveTask = nil
        stopAdMonitor(restoreVolume: true)
        phase = .idle
        offer = nil
        playbackURL = nil
        httpHeaders = [:]
    }

    public func markEnded(message: String = "This stream has ended.") {
        stopAdMonitor(restoreVolume: true)
        phase = .ended(message: message)
    }

    public func setChatVisible(_ visible: Bool) {
        chatVisible = visible
    }

    public func toggleChat() {
        chatVisible.toggle()
    }

    public func selectQuality(id: String) {
        guard let offer else { return }
        if id == TwitchStreamQuality.auto.id {
            apply(preference: .auto, offer: offer, audioOnly: false)
            return
        }
        if let quality = offer.qualities.first(where: { $0.id == id }) {
            if quality.isAudioOnly {
                enableAudioOnly()
            } else {
                previousVideoQualityID = quality.id
                apply(preference: TwitchQualityPreference.from(quality: quality), offer: offer, audioOnly: false)
            }
        }
    }

    public func enableAudioOnly() {
        guard let offer else { return }
        if !isAudioOnly {
            previousVideoQualityID = selectedQualityID
        }
        apply(preference: .audio, offer: offer, audioOnly: true)
    }

    public func restoreVideo() {
        guard let offer else { return }
        let preference: TwitchQualityPreference
        if let previousVideoQualityID,
           let quality = offer.qualities.first(where: { $0.id == previousVideoQualityID }) {
            preference = TwitchQualityPreference.from(quality: quality)
        } else {
            preference = settings.qualityPreference == .audio ? .auto : settings.qualityPreference
        }
        apply(preference: preference, offer: offer, audioOnly: false)
    }

    public func toggleAudioOnly() {
        if isAudioOnly {
            restoreVideo()
        } else {
            enableAudioOnly()
        }
    }

    public func dismissDelayBanner() {
        adBlock.dismissDelayBanner()
    }

    private func resolve(adProtection: TwitchAdProtectionMode) {
        resolveTask?.cancel()
        stopAdMonitor(restoreVolume: true)
        let current = UUID()
        generation = current
        phase = .resolving(step: "Looking for a proxy…")
        offer = nil
        playbackURL = nil

        resolveTask = Task { [weak self] in
            guard let self else { return }
            let login = self.stream.login
            let protection = self.forceUsher ? TwitchAdProtectionMode.off : adProtection
            do {
                let template = self.settings.customProxyTemplate
                let offer = try await withThrowingTaskGroup(of: TwitchPlaybackOffer.self) { group in
                    group.addTask {
                        try await self.client.resolvePlayback(
                            login: login,
                            adProtection: protection,
                            customProxyTemplate: template
                        )
                    }
                    group.addTask {
                        try await Task.sleep(nanoseconds: Self.resolveTimeoutNanoseconds)
                        throw TwitchError.message("Timed out while resolving the stream.")
                    }
                    let result = try await group.next()!
                    group.cancelAll()
                    return result
                }
                try Task.checkCancellation()
                guard self.generation == current else { return }

                if offer.delivery == .vodDelay {
                    self.phase = .resolving(step: "Playing with ~32 s delay…")
                }

                self.offer = offer
                self.httpHeaders = offer.httpHeaders
                var preference = self.settings.qualityPreference
                if self.settings.audioOnlyByDefault || preference == .audio {
                    preference = .audio
                }
                self.apply(preference: preference, offer: offer, audioOnly: preference == .audio)
                self.configureAdBlock(for: offer, protection: protection)
                self.phase = .ready
            } catch is CancellationError {
                return
            } catch {
                guard self.generation == current, !Task.isCancelled else { return }
                self.phase = .failed(TwitchErrorPresentation.map(error))
            }
        }
    }

    private func apply(preference: TwitchQualityPreference, offer: TwitchPlaybackOffer, audioOnly: Bool) {
        let picked = preference.pick(from: offer)
        selectedQualityID = picked.qualityID
        playbackURL = picked.url
        isAudioOnly = audioOnly
        if !audioOnly {
            previousVideoQualityID = picked.qualityID
        }
    }

    private func configureAdBlock(for offer: TwitchPlaybackOffer, protection: TwitchAdProtectionMode) {
        adBlock.reset()
        if offer.delivery == .vodDelay {
            adBlock.showsDelayBanner = !adBlock.delayBannerDismissed
        }
        guard protection.monitorsAds, offer.mayContainAds, let mediaURL = playbackURL else { return }
        startAdMonitor(mediaPlaylistURL: mediaURL, headers: offer.httpHeaders)
    }

    private func startAdMonitor(mediaPlaylistURL: URL, headers: [String: String]) {
        adMonitorTask?.cancel()
        adMonitorTask = Task { [weak self] in
            let stream = TwitchAdMonitor.events(mediaPlaylistURL: mediaPlaylistURL, headers: headers)
            for await probe in stream {
                guard let self, !Task.isCancelled else { return }
                self.adBlock.apply(probe: probe, monitorsAds: true)
            }
        }
    }

    private func stopAdMonitor(restoreVolume: Bool) {
        adMonitorTask?.cancel()
        adMonitorTask = nil
        if restoreVolume {
            adBlock.reset()
        }
    }
}
