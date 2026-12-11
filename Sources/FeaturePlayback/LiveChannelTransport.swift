#if canImport(SwiftUI) && canImport(UIKit)
import AVFoundation
import CoreModels
import CoreNetworking
import CoreUI
import SwiftUI

/// The bottom card's tabs. Guide's card is the EPG grid, taller than the rest.
enum LiveChannelCardTab: Hashable, CaseIterable {
    case info, onNow, guide

    var title: LocalizedStringResource {
        switch self {
        case .info:
            LocalizedStringResource(
                "player.category.info", defaultValue: "Info",
                comment: "Tab in the in-player options panel showing playback details."
            )
        case .onNow: LocalizedStringResource(
            "live.player.tab.onNow", defaultValue: "On Now",
            comment: "Tab beneath the live TV timeline showing what other channels are airing."
        )
        case .guide: LocalizedStringResource(
            "live.player.tab.guide", defaultValue: "Guide",
            comment: "Tab beneath the live TV timeline showing the channel guide under the video."
        )
        }
    }

    var identifier: String {
        switch self {
        case .info: "live-channel-info"
        case .onNow: "live-channel-on-now"
        case .guide: "live-channel-guide"
        }
    }
}

/// The expanded live channel's transport, built from the VOD player's parts.
///
/// Same stack as `PlayerControls`, bottom-up: the card, the tab row
/// (Info · On Now · Guide), the timeline, and the title with its button
/// badges. The card is a permanent member of the stack and the whole cluster is
/// parked by ONE offset — the VOD transport's rule 2 — so the reveal moves as a
/// unit. The track menus float in a layer of their own above the badges, so they
/// can never cover the timeline.
///
/// Remote: the timeline is the hub, as the scrub bar is for VOD. Select plays or
/// pauses, Up reaches the badges, Down lands on the last card tab and opens its
/// card. Channels change on the remote's Channel Up / Down buttons, handled by
/// the player rather than here.
struct LiveChannelOverlay: View {
    let title: String // l10n:content — provider-supplied channel name
    let logoURL: URL?
    let plozzChannelID: String?
    var plozzChannelMood: LibraryChannelArtworkMood? = nil
    let channelID: String
    let input: LiveChannelInput
    let program: LiveChannelProgramInfo?
    /// The guide's programmes before `program`, for a rewind window reaching past its start.
    let earlierPrograms: [LiveChannelProgramInfo]
    let libraryItem: LibraryChannelItem?
    let openLibraryItem: ((LibraryChannelItem) -> Void)?
    let phase: LiveChannelPlaybackPhase
    let isAtLiveEdge: Bool
    let behindLiveSeconds: TimeInterval
    let canPause: Bool
    let canGoLive: Bool
    /// How far back the stream's own window reaches, when it can be seeked through.
    let seekWindowSeconds: TimeInterval?
    var seekWithoutPausing = true
    /// Step through the window by a signed number of seconds (remote left/right).
    let onSeekBy: (TimeInterval) -> Void
    /// Land a set distance behind live (a drag along the touch timeline).
    let onSeekBehindLive: (TimeInterval) -> Void
    @FocusState.Binding var focus: LiveChannelControl?
    let onClose: () -> Void
    let onPrevious: () -> Void
    let onPlayPause: () -> Void
    let onGoLive: () -> Void
    let onNext: () -> Void
    let onMultiview: (() -> Void)?
    /// The EPG grid for the Guide card; nil hides the tab.
    let guideContent: ((LiveChannelGuideEmbedding) -> AnyView)?
    /// The remote's Guide button asked for the Guide card.
    let pendingGuideOpen: Bool
    let consumeGuideOpen: () -> Void
    /// The Guide card is showing, so its grid — not this layer — owns focus.
    let onGuideCardChange: (Bool) -> Void
    let loadOnNow: @MainActor () -> [LiveChannelOnNowItem]
    let onTuneChannel: ((String) -> Void)?
    let tracks: LiveChannelPlayerModel
    /// The VOD player's Playback Info overlay, toggled from the Info card.
    let diagnosticsEnabled: Bool
    let toggleDiagnostics: () -> Void
    /// True while the controls must stay up until the viewer dismisses them: a
    /// track menu, or the pill row with its card. Only the plain transport
    /// (title, badges, timeline) idles out.
    let onTracksPresentationChange: (Bool) -> Void
    let onControlActivity: () -> Void
    /// Touch only: a tap on the bare video with nothing open to put away.
    let onDismissControls: () -> Void
    var archiveSkipIntervals: @MainActor () -> (backward: SkipInterval, forward: SkipInterval) = {
        (PlaybackSettings.default.skipBackwardInterval, PlaybackSettings.default.skipForwardInterval)
    }
    var hasTouchGestureSurface = false
    var touchBackgroundTapRevision = 0
    var touchTimelineOnly = false
    var onTouchScrubbingChanged: (Bool) -> Void = { _ in }
    var onExpandPreview: (() -> Void)?
    var onCollapsePreview: (() -> Void)?
    var previewStatus: LocalizedStringResource?

    @Environment(\.playerCardMetrics) private var metrics
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.themePalette) private var palette
    @Environment(\.locale) private var locale
    @State private var openMenu: LiveChannelTrackMenuKind?
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var returningMenu: LiveChannelTrackMenuKind?
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    /// The VOD player's options panel, fed the channel's tracks: its model, the
    /// Subtitles screen it shows, its remembered heights, the Menu press that
    /// steps it back, and the focus inside it.
    @State private var trackOptions = PlayerControlsModel(audioDelayRange: PlayerAudioSyncAdjustment.liveRange)
    @State private var subtitleScreen: PlayerControls.SubtitleScreen = .tracks
    @State private var playbackScreen: PlayerControls.PlaybackScreen = .options
    @State private var audioScreen: PlayerControls.AudioScreen = .options
    @State private var panelHeights: [PlayerControls.Category: CGFloat] = [:]
    @State private var panelBackRequest = 0
    @FocusState private var panelFocus: PlayerControls.FocusSlot?
    @State private var cardOpen = false
    /// The tab the card draws, kept while it parks so it leaves showing what
    /// the viewer was looking at, and reopened by the next Down.
    @State private var cardTab: LiveChannelCardTab = .info
    @State private var onNowItems: [LiveChannelOnNowItem] = []
    /// Whether the grid should take focus on the playing channel as it opens.
    @State private var guideGrabsFocus = false
    /// When a pill last took native focus while the card was up; nil once
    /// focus has gone into the card. Arms the exit strip and Up press — read
    /// from the pill's own focus, since the shared state lags it (see
    /// `tabFocused`).
    @State private var tabFocusedAt: Date?
    @State private var focusedPill: LiveChannelCardTab?
    @State private var badgesTop: CGFloat = 0
    @State private var layerBottom: CGFloat = 0
    /// Touch: the overlay's own box, which sizes the cards (see `touchMetrics`).
    @State private var availableSize: CGSize = .zero
    /// A swipe or drag through the rewind window: where it would land, drawn on
    /// the timeline before anything seeks.
    @State private var scrub = LiveChannelTimelineScrub()
    @State private var scrubBehind: TimeInterval?
    /// A swipe's tail can arrive as a move command; it is not a 10 s step.
    @State private var scrubEndedAt: Date?
    /// The scrub preview above the playhead, and the position still to fetch
    /// while one fetch is under way (newest wins).
    @State private var scrubThumbnail: CGImage?
    @State private var scrubThumbnailWanted: TimeInterval?
    @State private var scrubThumbnailTask: Task<Void, Never>?
    /// A finger is on the remote's touch surface: its move commands are the
    /// swipe, which drags the playhead, never a 10 s step.
    @State private var scrubPanActive = false
    @State private var flickCommitTask: Task<Void, Never>?
    /// The timeline's own native focus, from its button style. `focus` can lag
    /// it (the shared state follows the pills; see `tabFocused`).
    @State private var timelineFocused = false

    /// Touch, stood up: the cards take their compact, shorter forms.
    private var isTouchPortrait: Bool {
        false
    }

    var body: some View {
        layout
            .onChange(of: scrubBehind) { _, behind in scrubMoved(behind) }
            // A finger held still is still scrubbing: keep the transport up
            // until it lifts, which is what confirms the position.
            .task(id: scrubBehind != nil) {
                guard scrubBehind != nil else { return }
                while !Task.isCancelled, scrubBehind != nil {
                    onControlActivity()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        .environment(\.channelLogoPreservesSourceCorners, true)
        .playerPlatformAppearance()
        .animation(.easeInOut(duration: 0.2), value: openMenu)
        .animation(.easeInOut(duration: 0.3), value: styleEditing)
        .onChange(of: trackOptionsSource, initial: true) { _, source in syncTrackOptions(source) }
        .onChange(of: locale.identifier) { syncTrackOptions(trackOptionsSource) }
        .onChange(of: focus) { _, control in focusChanged(control) }
        .onChange(of: openMenu != nil || cardOpen || mobileOptionsBusy) { _, pinned in
            onTracksPresentationChange(pinned)
        }
        .onChange(of: cardOpen && cardTab == .guide) { _, showing in onGuideCardChange(showing) }
        .onChange(of: pendingGuideOpen, initial: true) { _, pending in
            guard pending else { return }
            consumeGuideOpen()
            guideGrabsFocus = true
            if cardOpen { select(.guide) } else { openCard(.guide) }
        }
        .task {
            guard let surface = LiveChannelScreenshotHook.pendingSurface else { return }
            LiveChannelScreenshotHook.pendingSurface = nil
            try? await Task.sleep(for: .milliseconds(600))
            switch surface {
            case .info: openCard(.info)
            case .onNow: openCard(.onNow)
            case .guide: openCard(.guide)
            case .playback: toggleMenu(.playback)
            }
        }
        .onChange(of: channelID) { _, _ in
            trackOptions.audioSyncAdjustment.cancel()
            resetScrub()
            invalidateMobileMenu()
        }
        .onChange(of: input) { _, _ in
            trackOptions.audioSyncAdjustment.cancel()
            resetScrub()
            invalidateMobileMenu()
        }
        .onChange(of: seekWindowSeconds == nil) { _, unavailable in
            if unavailable { resetScrub() }
        }
        .onDisappear {
            trackOptions.audioSyncAdjustment.cancel()
            invalidateMobileMenu()
            resetScrub()
            onTracksPresentationChange(false)
        }
        .defaultFocus($focus, .timeline)
        .observingSystemPlaybackAudio(trackOptions.systemAudio, isVisible: true)
        .onChange(of: openMenu.map(hasTVMenu) ?? true) { _, available in
            if !available { closeMenu() }
        }
        .onChange(of: returningMenu.map(hasTVMenu) ?? true) { _, available in
            if !available { returningMenu = nil; focus = .timeline }
        }
        .onExitCommand(perform: handleExit)
        .background(TVFocusActivityObserver(onActivity: onControlActivity))
    }

    private var mobileOptionsBusy: Bool {
        false
    }

    private func invalidateMobileMenu() {
    }

    @ViewBuilder
    private var layout: some View {
        ZStack(alignment: .top) {
            // Measured as a sibling so it is the same box the menu layer is laid
            // out in (VOD transport rule 1).
            Color.clear
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                    layerBottom = $0.maxY
                    availableSize = $0.size
                }
            scrim
                .opacity(styleEditing ? 0 : 1)
            topBar
                .opacity(styleEditing ? 0 : 1)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                bottomCluster
            }
            .opacity(styleEditing ? 0 : 1)
            menuLayer
        }
        .ignoresSafeArea()
    }

    // MARK: Layout constants (see `PlayerControls` for the parking arithmetic)

    private static let horizontalMargin: CGFloat = 60
    private static let bottomMargin: CGFloat = 48
    private static let cardGap: CGFloat = 32
    private static let stackSpacing: CGFloat = 18
    private static let panelLift: CGFloat = 18
    private static var cardCatchUp: CGFloat { max(0, bottomMargin - cardGap) }
    private static var cardBottomPad: CGFloat { max(0, horizontalMargin - bottomMargin) }
    private var cardLift: CGFloat { cardHeight + Self.cardBottomPad + Self.cardGap }

    /// Every card shares VOD's height except the guide, which needs room for
    /// several rows. The pill row rises with it rather than covering it.
    private var cardHeight: CGFloat {
        cardTab == .guide ? 540 : metrics.cardHeight
    }

    private var availableTabs: [LiveChannelCardTab] {
        LiveChannelCardTab.allCases.filter { $0 != .guide || guideContent != nil }
    }
    private var revealClock: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .smooth(duration: 0.5)
    }

    private var status: LocalizedStringResource {
        if input.isArchive, phase == .playing { return "REPLAY" }
        return phase.statusLabel(isAtLiveEdge: isAtLiveEdge, isScheduledChannel: plozzChannelID != nil)
    }

    // MARK: Chrome

    private var scrim: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: min(geometry.size.height * 0.25, 220))
                Spacer(minLength: 0)
                LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                    .frame(height: max(geometry.size.height * 0.55, 420))
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }

    /// Only what has nowhere better to live: the library title shortcut, and on
    /// touch the close control a remote's Menu button provides.
    private var topBar: some View {
        HStack(spacing: 18) {
            Spacer(minLength: 0)
            libraryButton
        }
        .foregroundStyle(.white)
        .padding(.horizontal, Self.horizontalMargin)
        .padding(.top, 60)
        .opacity(cardOpen ? 0 : 1)
        .plozzFocusSection()
    }

    // MARK: Bottom cluster

    private var bottomCluster: some View {
        VStack(alignment: .leading, spacing: Self.stackSpacing) {
            VStack(alignment: .leading, spacing: Self.stackSpacing) {
                titleAndBadgesRow
                timelineRow
                    .reportSubtitleControlsFrame(
                        in: tracks.subtitles.controlsLayout, region: .timeline, isVisible: !cardOpen && !styleEditing
                    )
                    // Steps aside for the card, in place, so nothing reflows.
                    .opacity(cardOpen ? 0 : 1)
                    .allowsHitTesting(!cardOpen)
                tabRow
            }
            .reportSubtitleControlsFrame(
                in: tracks.subtitles.controlsLayout, region: .transport, isVisible: !cardOpen && !styleEditing
            )
            card
                .reportSubtitleControlsFrame(
                    in: tracks.subtitles.controlsLayout, region: .card, isVisible: cardOpen && !styleEditing
                )
                .padding(.top, Self.cardGap - Self.stackSpacing)
                .padding(.bottom, Self.cardBottomPad)
                .offset(y: cardOpen ? 0 : Self.cardCatchUp)
                .disabled(!cardOpen)
        }
        // THE reveal: one transform over a fixed stage (VOD rule 2).
        .offset(y: cardOpen ? 0 : cardLift)
        .animation(revealClock, value: cardOpen)
        .padding(.horizontal, Self.horizontalMargin)
        .padding(.bottom, Self.bottomMargin)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var titleAndBadgesRow: some View {
        HStack(alignment: .bottom, spacing: 32) {
            titleBlock
                .reportSubtitleControlsFrame(
                    in: tracks.subtitles.controlsLayout, region: .title,
                    isVisible: !cardOpen && !styleEditing
                )
                .opacity(openMenu == nil && !cardOpen ? 1 : 0)
                .animation(.easeInOut(duration: 0.28), value: openMenu == nil)
            badges
                .layoutPriority(1)
        }
    }

    /// The VOD title block, live flavoured: the channel line sits where the
    /// episode line does, the programme where the series title does.
    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                ChannelLogoArtwork(
                    name: title, logoURL: logoURL, size: Self.logoSize,
                    cornerRadius: 8, plozzChannelID: plozzChannelID, plozzChannelMood: plozzChannelMood
                )
                if program != nil {
                    Text(title)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                }
                LiveChannelStatusPill(status: status, isLive: !input.isArchive && isAtLiveEdge && phase == .playing)
                if let rewindAvailability {
                    Label {
                        Text(rewindAvailability)
                    } icon: {
                        Image(systemName: "backward.end")
                    }
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                    .accessibilityIdentifier("live-rewind-available")
                }
            }
            Text(program?.title ?? title)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .shadow(color: .black.opacity(0.4), radius: 4, y: 1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var libraryButton: some View {
        if let libraryItem, let openLibraryItem {
            libraryTitleButton(
                LibraryChannelNavigationButton(item: libraryItem, action: openLibraryItem)
                    .focused($focus, equals: .openLibraryTitle)
            )
            .disabled(openMenu != nil || cardOpen || menuReturnLocksOut(.openLibraryTitle))
        }
    }

    @ViewBuilder
    private func libraryTitleButton(_ button: some View) -> some View {
        button.buttonStyle(InfoActionButtonStyle(prominent: false))
    }

    private static var logoSize: CGSize {
        CGSize(width: 72, height: 44)
    }

    // MARK: Track options (the VOD player's panel)

    /// Everything the options panel shows, as one value to follow.
    private struct TrackOptionsSource: Equatable {
        var volumeBoost: PlayerVolumeBoost
        var audio: [MediaTrack]
        var subtitles: [MediaTrack]
        var selectedAudio: Int?
        var selectedSubtitle: Int?
        var style: SubtitleStyle
        var isHDR: Bool
        var capabilities: PlayerEngineCapabilities
    }

    private var trackOptionsSource: TrackOptionsSource {
        TrackOptionsSource(
            volumeBoost: tracks.volumeBoost,
            audio: tracks.audioTracks, subtitles: tracks.subtitleTracks,
            selectedAudio: tracks.selectedAudioID, selectedSubtitle: tracks.selectedSubtitleID,
            style: tracks.subtitles.style, isHDR: tracks.subtitles.isHDR,
            capabilities: menuCapabilities
        )
    }

    private var menuCapabilities: PlayerEngineCapabilities {
        if tracks.continuesExternally { return tracks.engine.capabilities.subtracting(.videoZoom) }
        return tracks.engine.capabilities
    }

    /// The channel's tracks as the VOD menus list them (`TrackMenuBuilder`: the
    /// same labels, and an Off row for subtitles), with the live style.
    private func syncTrackOptions(_ source: TrackOptionsSource) {
        guard !tracks.engine.isSessionReloading else { return }
        trackOptions.audioOptions = TrackMenuBuilder.audioOptions(
            tracks: source.audio, selectedID: source.selectedAudio, preferred: [], locale: locale
        )
        trackOptions.subtitleOptions = TrackMenuBuilder.subtitleOptions(
            tracks: source.subtitles, selectedID: source.selectedSubtitle, preferred: [], detectedLanguages: [:], locale: locale
        )
        trackOptions.subtitleStyle = source.style
        trackOptions.subtitlesRenderHDR = source.isHDR
        trackOptions.engineCapabilities = source.capabilities
        trackOptions.audioDelaySeconds = tracks.engine.audioDelaySeconds
        trackOptions.volumeBoost = source.volumeBoost
        trackOptions.secondarySubtitleImagePrimaryFormat = TrackMenuBuilder.imagePrimaryFormat(
            selectedPrimaryID: source.selectedSubtitle, engineTracks: source.subtitles, providerTracks: []
        )
        // A live channel has nothing to search.
        trackOptions.subtitleDownload.canSearch = false
    }

    private var trackActions: PlayerOptionsActions {
        let tracks = tracks
        var actions = PlayerOptionsActions()
        actions.selectAudio = { id in
            if let track = tracks.audioTracks.first(where: { $0.id == id }) { tracks.selectAudio(track) }
        }
        actions.selectSubtitle = { id in
            tracks.selectSubtitle(
                id == PlayerTrackOption.offID ? nil : tracks.subtitleTracks.first { $0.id == id }
            )
        }
        actions.setSubtitleStyle = { tracks.setSubtitleStyle($0) }
        actions.setVolumeBoost = { boost, replacingSpatialAudio in
            guard tracks.matchesSource(channelID: channelID, input: input),
                  tracks.engine.capabilities.contains(.volumeBoost) else { return }
            tracks.setVolumeBoost(boost, replacingSpatialAudio: replacingSpatialAudio)
            trackOptions.volumeBoost = tracks.volumeBoost
        }
        actions.setAudioDelay = { value in
            guard tracks.matchesSource(channelID: channelID, input: input),
                  tracks.engine.capabilities.contains(.audioDelay), value.isFinite else { return }
            let range = trackOptions.audioSyncAdjustment.range
            tracks.engine.setAudioDelay(min(range.upperBound, max(range.lowerBound, value)))
            trackOptions.audioDelaySeconds = tracks.engine.audioDelaySeconds
        }
        actions.togglePlayPause = onPlayPause
        return actions
    }

    /// The Style editor (or one of its screens) is up: as in VOD, the panel
    /// pins to the top and the transport steps aside so the subtitles show.
    private var styleEditing: Bool {
        openMenu == .subtitles && subtitleScreen.isStyleFamily
    }

    @ViewBuilder
    private func optionsPanel(_ kind: LiveChannelTrackMenuKind) -> some View {
        PlayerOptionsPanel(
            category: kind.category, model: trackOptions, palette: palette, actions: trackActions,
            subtitleScreen: $subtitleScreen, heightCache: $panelHeights, focus: $panelFocus,
            close: closeMenu, backRequest: panelBackRequest,
            maximumHeight: max(
                0,
                availableSize.height - Self.horizontalMargin
                    - (styleEditing ? Self.horizontalMargin : menuBottomInset)
            ),
            // A live channel draws one subtitle line.
            offersDualSubtitles: false,
            playbackScreen: $playbackScreen, videoZoom: tracks.videoZoom,
            audioScreen: $audioScreen, additionalPlaybackRows: multiviewRows
        )
        .reportSubtitleControlsFrame(in: tracks.subtitles.controlsLayout, region: .menu, isVisible: !styleEditing)
        .id(kind)
        .plozzFocusSection()
    }

    // Let tvOS recover directly to the opener when the focused menu row disappears.
    // Otherwise the much wider timeline wins the native recovery before the badge.
    private func menuReturnLocksOut(_ control: LiveChannelControl) -> Bool {
        if let returningMenu { return returningMenu.control != control }
        return false
    }

    // MARK: Badges

    private var showsAudio: Bool {
        if !trackOptions.engineCapabilities.intersection([.audioDelay, .volumeBoost]).isEmpty { return true }
        return Self.showsAudio(trackCount: tracks.audioTracks.count, systemAudio: trackOptions.systemAudio)
    }

    static func showsAudio(trackCount: Int, systemAudio: SystemPlaybackAudio) -> Bool {
        trackCount > 1 || !systemAudio.availableSettings.isEmpty
    }

    private func hasTVMenu(_ kind: LiveChannelTrackMenuKind) -> Bool {
        switch kind {
        case .audio: showsAudio
        case .subtitles: showsSubtitles
        case .playback: showsZoom || onMultiview != nil
        }
    }

    private var multiviewRows: [PlayerOptionsRowSpec] {
        guard let onMultiview else { return [] }
        return [.init(slot: PlaybackOptionsPane.multiviewSlot, title: "Multiview", kind: .action {
            closeMenu()
            onMultiview()
        })]
    }

    /// Subtitles once the stream offers any, as VOD.
    private var showsSubtitles: Bool { !tracks.subtitleTracks.isEmpty }
    private var showsZoom: Bool {
        tracks.engine.capabilities.contains(.videoZoom) && !tracks.continuesExternally
    }

    private var firstToolbarControl: LiveChannelControl {
        if canGoLive { return .goLive }
        if showsAudio { return .audio }
        return showsSubtitles ? .subtitles : .playback
    }

    private func acceptsToolbarFocus(_ control: LiveChannelControl) -> Bool {
        voiceOverEnabled || !timelineFocused || control == firstToolbarControl
    }

    /// VOD's track-control badges, plus the live-only actions.
    private var badges: some View {
        HStack(spacing: 20) {
            if canGoLive {
                Button(action: onGoLive) {
                    Label(LibraryChannelPlaybackCopy.returnToCurrentTitle(isScheduledChannel: plozzChannelID != nil),
                          systemImage: "forward.end.fill").labelStyle(.titleAndIcon)
                }
                .playerGlassButton(prominent: true)
                .focused($focus, equals: .goLive)
                .allowsHitTesting(acceptsToolbarFocus(.goLive))
                .disabled(openMenu != nil || cardOpen || menuReturnLocksOut(.goLive))
                .padding(.trailing, 16)
                .accessibilityIdentifier("live-channel-go-live")
            }
            if showsAudio {
                badge(
                    LiveChannelTrackMenuKind.audio.title, systemImage: LiveChannelTrackMenuKind.audio.icon,
                    control: .audio, prominent: openMenu == .audio
                ) { toggleMenu(.audio) }
                    .accessibilityIdentifier("live-channel-audio")
            }
            if showsSubtitles {
                badge(
                    LiveChannelTrackMenuKind.subtitles.title, systemImage: LiveChannelTrackMenuKind.subtitles.icon,
                    control: .subtitles, prominent: openMenu == .subtitles
                ) { toggleMenu(.subtitles) }
                    .accessibilityIdentifier("live-channel-subtitles")
            }
            if showsZoom || onMultiview != nil {
                badge("More", systemImage: "ellipsis", control: .playback, prominent: openMenu == .playback) {
                    toggleMenu(.playback)
                }
                .accessibilityIdentifier("live-channel-playback")
            }
        }
        .background {
            if openMenu == nil, !cardOpen {
                TVFocusActivityObserver(onActivity: {}, observesDirectionalPresses: false,
                                        onFailedMove: recoverMoveFromToolbar)
            }
        }
        .reportSubtitleControlsFrame(
            in: tracks.subtitles.controlsLayout, region: .trackControls, isVisible: !cardOpen && !styleEditing
        )
        .opacity(cardOpen ? 0 : 1)
        .plozzFocusSection()
        // GLOBAL, so the reading includes the cluster's parking offset.
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top in
            // Frozen while the card is up: nothing can open a menu then, and
            // republishing through the reveal would rewrite state every frame.
            if !cardOpen { badgesTop = top }
        }
    }

    // Successful moves stay native. Down exits the whole row, not just More.
    private func recoverMoveFromToolbar(_ direction: MoveCommandDirection) {
        guard openMenu == nil, !cardOpen else { return }
        let destination: LiveChannelControl
        switch direction {
        case .left where layoutDirection == .leftToRight, .right where layoutDirection == .rightToLeft:
            guard focus == .playback else { return }
            if showsSubtitles { destination = .subtitles }
            else if showsAudio { destination = .audio }
            else if canGoLive { destination = .goLive }
            else { destination = .timeline }
        case .down: destination = .timeline
        default: return
        }
        returningMenu = nil
        focus = destination
    }

    private func badge(
        _ title: LocalizedStringResource, systemImage: String, control: LiveChannelControl,
        prominent: Bool = false, action: @escaping () -> Void
    ) -> some View {
        PlayerControlButton(title, systemImage: systemImage, prominent: prominent, action: action)
        .focused($focus, equals: control)
        .disabled(openMenu != nil || cardOpen || menuReturnLocksOut(control))
        .allowsHitTesting(acceptsToolbarFocus(control))
        .background {
            if returningMenu?.control == control {
                NativeFocusRegionObserver { returningMenu = nil }
            }
        }
    }

    /// The open track menu, resting just above the badges that opened it.
    ///
    /// Its own layer rather than an overlay on the badges: an overlay is sized
    /// and placed from the badges' box, and a menu taller than that box ended
    /// up hanging down over the timeline.
    @ViewBuilder
    private var menuLayer: some View {
        if let openMenu {
            VStack(spacing: 0) {
                // Style pins to the TOP, as VOD's does, so its height changes
                // extend downward; every other menu rests above its buttons.
                if !styleEditing { Spacer(minLength: 0) }
                optionsPanel(openMenu)
                if styleEditing { Spacer(minLength: 0) }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, Self.horizontalMargin)
            .padding(.top, Self.horizontalMargin)
            .padding(.bottom, styleEditing ? Self.horizontalMargin : menuBottomInset)
            .transition(.scale(scale: 0.9, anchor: .bottomTrailing).combined(with: .opacity))
        }
    }

    private var menuBottomInset: CGFloat {
        guard layerBottom > badgesTop, badgesTop > 0 else { return 320 }
        return layerBottom - badgesTop + Self.panelLift
    }

    // MARK: Timeline

    private var rewindAvailability: LocalizedStringResource? {
        guard !input.isArchive, let seconds = seekWindowSeconds, seconds.isFinite, seconds >= 1 else { return nil }
        let whole = seconds < 60 ? seconds.rounded(.down) : (seconds / 60).rounded(.down) * 60
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 60 ? [.seconds] : [.hours, .minutes]
        let duration = Duration.seconds(whole).formatted(.units(allowed: units, width: .abbreviated).locale(locale))
        return LocalizedStringResource("Rewind up to \(duration)", locale: locale,
                                       comment: "Available live TV history; the duration is measured back from live.")
    }

    @ViewBuilder
    private var timelineRow: some View {
        Button(action: timelineSelected) { timeline }
            .buttonStyle(LiveChannelTimelineButtonStyle { focused in
                timelineFocused = focused
                if focused { leftTabRow() } else { resetScrub() }
            })
            .background(timelineScrubPan)
            // VOD's left/right skip, through the stream's own rewind window.
            .onMoveCommand { direction in
                guard seekWindowSeconds != nil, !scrubPanActive,
                      scrubEndedAt.map({ Date().timeIntervalSince($0) > 0.5 }) ?? true else { return }
                guard scrubBehind == nil else { return }
                switch direction {
                case .left: onSeekBy(-Self.seekStep)
                case .right: onSeekBy(Self.seekStep)
                default: break
                }
            }
            .focusEffectDisabled()
            .focused($focus, equals: .timeline)
            .disabled(openMenu != nil || menuReturnLocksOut(.timeline))
            .accessibilityIdentifier("live-channel-timeline")
            .accessibilityLabel(Text(status))
            .accessibilityValue(rewindAvailability.map { Text($0) } ?? Text(verbatim: ""))
    }

    @ViewBuilder private var timeline: some View {
        if input.isArchive {
            GuideArchiveTimeline(model: tracks, scrubRemaining: $scrubBehind, canSeek: seekWindowSeconds != nil)
        } else {
            liveTimeline
        }
    }

    private var liveTimeline: some View {
        LiveChannelTimeline(
            program: program,
            earlierPrograms: earlierPrograms,
            seekWindowSeconds: seekWindowSeconds,
            behindLiveSeconds: behindLiveSeconds,
            isAtLiveEdge: isAtLiveEdge,
            isPaused: phase == .paused,
            holdsFocusedShape: cardOpen,
            followsRemotePan: scrubPanActive,
            scrubBehind: $scrubBehind,
            scrubThumbnail: scrubThumbnail,
            showsScrubThumbnail: tracks.offersScrubThumbnails,
            previewAvailableSize: timelinePreviewSize,
            seekToBehindLive: seekWindowSeconds == nil ? nil : onSeekBehindLive
        )
        .id(channelID)
    }

    private var timelinePreviewSize: CGSize {
        availableSize
    }

    /// The remote's touch surface scrubs while the timeline holds focus.
    private var timelineScrubPan: some View {
        LiveChannelTimelineScrubPan(
            isEnabled: timelineFocused && seekWindowSeconds != nil && openMenu == nil && !cardOpen,
            began: {
                flickCommitTask?.cancel()
                flickCommitTask = nil
                scrubPanActive = true
                let remaining = input.isArchive ? max(0, tracks.archiveDuration - tracks.archiveDisplayTime) : behindLiveSeconds
                scrub.begin(behindLive: scrubBehind ?? remaining, continuingFlick: scrubBehind != nil)
            },
            changed: { translation, speed in
                guard scrubPanActive, let window = seekWindowSeconds else { return }
                scrub.change(
                    translationX: Double(translation.x), translationY: Double(translation.y),
                    speed: speed, windowSeconds: window, isArchive: input.isArchive,
                    canScrub: seekWithoutPausing || phase == .paused,
                    sampleTime: CACurrentMediaTime()
                )
                // Undecided or vertical leaves any pending position where it is.
                if let behind = scrub.behindLive {
                    onControlActivity()
                    scrubBehind = behind
                }
            },
            ended: { committed in
                guard scrubPanActive else { return }
                let bridge = scrub.bridgesOnLift
                if scrub.handledHorizontalPan { scrubEndedAt = Date() }
                scrubPanActive = false
                scrub.cancel()
                if !committed {
                    resetScrub()
                } else if bridge, scrubBehind != nil {
                    flickCommitTask = Task { @MainActor in
                        try? await Task.sleep(for: ScrubGestureInterpreter.flickBridgeWindow)
                        guard !Task.isCancelled else { return }
                        commitScrub()
                    }
                } else {
                    commitScrub()
                }
            }
        )
    }

    /// One remote press through the rewind window.
    static let seekStep: TimeInterval = 10

    private func timelineSelected() {
        if scrubBehind != nil {
            scrubEndedAt = Date()
            commitScrub()
        } else {
            onPlayPause()
        }
    }

    private func commitScrub() {
        if let landing = scrubBehind { onSeekBehindLive(landing) }
        resetScrub()
    }

    private func resetScrub() {
        flickCommitTask?.cancel()
        flickCommitTask = nil
        scrubThumbnailTask?.cancel()
        scrubThumbnailTask = nil
        scrubThumbnailWanted = nil
        scrubThumbnail = nil
        scrubPanActive = false
        scrub.cancel()
        scrubBehind = nil
    }

    /// Fetches the preview for where the scrub is now. A fetch in flight runs
    /// to completion (its segment is cached for the way back) and the next one
    /// starts from wherever the scrub has moved to by then.
    private func scrubMoved(_ behind: TimeInterval?) {
        guard let behind else {
            scrubThumbnailTask?.cancel()
            scrubThumbnailTask = nil
            scrubThumbnail = nil
            scrubThumbnailWanted = nil
            return
        }
        scrubThumbnailWanted = behind
        guard tracks.offersScrubThumbnails, scrubThumbnailTask == nil else { return }
        scrubThumbnailTask = Task { @MainActor in
            while !Task.isCancelled, let target = scrubThumbnailWanted {
                scrubThumbnailWanted = nil
                let image = await tracks.scrubThumbnail(behindLive: target, maxWidth: Self.scrubThumbnailPixels)
                guard !Task.isCancelled else { return }
                if scrubBehind != nil { scrubThumbnail = image }
            }
            guard !Task.isCancelled else { return }
            scrubThumbnailTask = nil
        }
    }

    /// The preview variant's own width (`LiveHLSScrubThumbnails`): sharp in
    /// the box without upscaling the frame first.
    static let scrubThumbnailPixels = 640

    // MARK: Tabs

    /// VOD's tab row: the card tabs switch the card on focus, like a segmented
    /// control; Guide opens the guide.
    private var tabRow: some View {
        HStack(spacing: 20) {
            ForEach(availableTabs, id: \.self) { tab in
                Button { toggleCard(tab) } label: {
                    // The label reports the tab's own native focus, so the card
                    // follows focus without waiting for a Select press.
                    FocusReporting { focused in
                        if focused {
                            tabFocused(tab)
                            focusedPill = tab
                            tabFocusedAt = .now
                        } else if focusedPill == tab {
                            focusedPill = nil
                            // Gone into the card (the guide grid reports
                            // nothing), not along the row or onto the strip.
                            DispatchQueue.main.async {
                                if focusedPill == nil, focus != .cardExit { tabFocusedAt = nil }
                            }
                        }
                    } content: {
                        Text(tab.title)
                    }
                }
                    // Applied as a style, as VOD's tab row does, so it reads the
                    // player's environment: with glass off for performance the
                    // tabs frost along with every panel and card.
                    .buttonStyle(PlayerTabButtonStyle(
                        focused: focusedPill == tab, selected: cardOpen && cardTab == tab
                    ))
                    .focused($focus, equals: .cardTab(tab))
                    .disabled(!isFocusable(.cardTab(tab)))
                    .accessibilityIdentifier(tab.identifier)
                    .reportSubtitleControlsFrame(
                        in: tracks.subtitles.controlsLayout, region: .tab(tab.identifier), isVisible: !styleEditing
                    )
            }
            Spacer(minLength: 20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // Rides as an overlay so it adds no layout of its own.
        .overlay(alignment: .top) { cardExitGuide }
        .plozzFocusSection()
        // Only presses made ON the row reach here — the card is a sibling —
        // but the press that moved focus onto a pill can arrive after that
        // focus, so the pill must have settled before Up counts.
        .plozzMoveCommand { direction in
            guard direction == .up, cardOpen, let tabFocusedAt,
                  Date.now.timeIntervalSince(tabFocusedAt) > 0.3 else { return }
            exitCard()
        }
    }

    /// Something for Up to land on above the open card's tab row.
    ///
    /// With the card up everything above the row steps aside — faded and
    /// disabled — so tvOS had nowhere to move and Up did nothing; only Menu
    /// got back. Focus landing here closes the card and returns to the
    /// timeline (see `focusChanged`). VOD's `infoExitGuide`, same reasoning:
    /// act on where focus lands, not on the press.
    @ViewBuilder
    private var cardExitGuide: some View {
        if cardExitGuideActive {
            // A button reporting its own native focus, like the pills: the
            // shared focus state alone never registered the landing.
            Button(action: exitCard) {
                // Not `Color.clear`: UIKit won't focus a fully transparent view.
                Color.black.opacity(0.001)
                    .frame(height: 8)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(LiveChannelTimelineButtonStyle { focused in
                if focused { exitCard() }
            })
            .focusEffectDisabled()
            .focused($focus, equals: .cardExit)
            .offset(y: -26)
        }
    }

    /// Only while focus is on the pill row, so Up from inside the card stops
    /// on a pill first.
    private var cardExitGuideActive: Bool {
        cardOpen && openMenu == nil && tabFocusedAt != nil
    }

    /// With the card closed only the tab it last showed is in the focus order,
    /// so Down from the timeline has exactly one place to land — VOD's
    /// `entryFocusTarget`, made structural. Open, the whole row is reachable.
    /// Touch has no focus order to narrow.
    private func isFocusable(_ control: LiveChannelControl) -> Bool {
        guard openMenu == nil else { return false }
        return !menuReturnLocksOut(control) && (cardOpen || control == .cardTab(cardTab))
    }

    @ViewBuilder
    private var card: some View {
        Group {
            switch cardTab {
            case .info:
                LiveChannelInfoCard(
                    title: title, logoURL: logoURL, plozzChannelID: plozzChannelID,
                    plozzChannelMood: plozzChannelMood, program: program,
                    compact: isTouchPortrait,
                    diagnosticsEnabled: diagnosticsEnabled, toggleDiagnostics: toggleDiagnostics,
                    focus: $focus
                )
            case .onNow:
                LiveChannelOnNowPanel(
                    items: onNowItems, currentChannelID: channelID,
                    focus: $focus, isCardOpen: cardOpen, select: selectOnNow
                )
            case .guide:
                if let guideContent {
                    guideCard(guideContent)
                }
            }
        }
        .frame(height: cardHeight)
    }

    /// The EPG grid in the Info card's container — the same panel surface,
    /// padding and corner as every other card, so the Guide reads as one of
    /// them rather than a grid laid straight over the picture.
    private func guideCard(_ content: (LiveChannelGuideEmbedding) -> AnyView) -> some View {
        guideGrid(content)
            .padding(metrics.contentPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            // Concentric with the panel: its radius less the padding inside it.
            .clipShape(RoundedRectangle(
                cornerRadius: max(0, metrics.panelCornerRadius - metrics.contentPadding), style: .continuous
            ))
            .modifier(PanelGlassBackground(cornerRadius: metrics.panelCornerRadius, mediaGlass: true))
    }

    @ViewBuilder
    private func guideGrid(_ content: (LiveChannelGuideEmbedding) -> AnyView) -> some View {
        let grid = content(LiveChannelGuideEmbedding(
            back: { focus = .cardTab(.guide) },
            didTune: {
                closeCard()
                focus = .timeline
            },
            focusesPlayingChannel: guideGrabsFocus
        ))
        // A fresh grid when the Guide button asks for focus.
        .id(guideGrabsFocus)
        // The grid runs on below the card; fade it out rather than cut it off.
        grid.mask {
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: 0.8),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    // MARK: Behaviour

    private func focusChanged(_ control: LiveChannelControl?) {
        switch control {
        case .cardTab(let tab):
            tabFocused(tab)
        case .timeline, .audio, .subtitles, .goLive, .playback, .openLibraryTitle:
            // Leaving the tab row upward is leaving the card, as in VOD.
            if cardOpen { closeCard() }
        case .cardExit:
            exitCard()
        case .onNowItem, .trackRow, .playbackInfo:
            // Into the card: Up from here belongs to the pill first.
            tabFocusedAt = nil
        default:
            break
        }
    }

    /// Focus alone opens the card, or switches it when it is already up.
    ///
    /// Driven from the tab's own native focus (its label reports it)
    /// as well as the shared focus state: the state is written by the parent
    /// view, and arriving here through it alone left the card closed until
    /// Select was pressed.
    private func tabFocused(_ tab: LiveChannelCardTab) {
        if !cardOpen {
            openCard(tab)
        } else if tab != cardTab {
            // A content swap under an open card, never a second reveal — but
            // the Guide card is taller, so its height change travels.
            withAnimation(revealClock) { select(tab) }
        }
    }

    /// Native focus on anything other than the tab row takes the card down.
    private func leftTabRow() {
        if cardOpen { closeCard() }
    }

    private func select(_ tab: LiveChannelCardTab) {
        if tab != .guide { guideGrabsFocus = false }
        if tab == .onNow { onNowItems = loadOnNow() }
        cardTab = tab
    }

    private func openCard(_ tab: LiveChannelCardTab) {
        select(tab)
        withAnimation(revealClock) { cardOpen = true }
    }

    private func closeCard() {
        guideGrabsFocus = false
        tabFocusedAt = nil
        withAnimation(revealClock) { cardOpen = false }
    }

    /// Up out of the pill row: the card goes and the timeline comes back.
    private func exitCard() {
        guard cardOpen else { return }
        closeCard()
        focus = .timeline
    }

    private func toggleCard(_ tab: LiveChannelCardTab) {
        if cardOpen, cardTab == tab {
            closeCard()
            focus = .timeline
        } else if cardOpen {
            select(tab)
        } else {
            openCard(tab)
        }
    }

    private func selectOnNow(_ item: LiveChannelOnNowItem) {
        closeCard()
        focus = .timeline
        guard item.channelID != channelID else { return }
        onTuneChannel?(item.channelID)
    }

    private func toggleMenu(_ kind: LiveChannelTrackMenuKind) {
        guard hasTVMenu(kind) else { return }
        if openMenu == kind {
            closeMenu()
            return
        }
        subtitleScreen = .tracks
        playbackScreen = .options
        audioScreen = .options
        openMenu = kind
        // After tvOS's own default-focus pass over the new rows — see
        // `PlayerControls.restoreFocus`.
        let target = PlayerOptionsPanel.preferredFocus(
            for: kind.category, subtitleScreen: .tracks, model: trackOptions, additionalPlaybackRows: multiviewRows
        )
        DispatchQueue.main.async { panelFocus = target }
    }

    private func closeMenu() {
        returningMenu = openMenu.flatMap { hasTVMenu($0) ? $0 : nil }
        let returnFocus = returningMenu?.control ?? .timeline
        openMenu = nil
        subtitleScreen = .tracks
        playbackScreen = .options
        audioScreen = .options
        DispatchQueue.main.async { focus = returnFocus }
    }

    private func handleExit() {
        if scrubBehind != nil {
            resetScrub()
            return
        }
        if (openMenu == .subtitles && subtitleScreen != .tracks)
            || (openMenu == .playback && playbackScreen != .options)
            || (openMenu == .audio && audioScreen != .options) {
            panelBackRequest &+= 1
        } else if openMenu != nil {
            closeMenu()
        } else if cardOpen {
            closeCard()
            focus = .timeline
        } else {
            onClose()
        }
    }
}

            #if canImport(SwiftUI, _version: 8.0.85)
            if #available(iOS 27.1, *), insets.left != insets.right {
                let occlusions = window.reservedRegions(kind: .occlusion).map(\.frame)
                value.cameraCorners = occlusions.filter { rect in
                    (rect.minY <= bounds.minY || rect.maxY >= bounds.maxY) && rect.height < bounds.height
                        && (insets.left > insets.right ? rect.minX <= bounds.minX : rect.maxX >= bounds.maxX)
                }
                // The window can still reserve its browsing toolbar's edge in a
                // fullscreen player. That strip isn't a physical display cutout.
                let bar = window.traitCollection.verticalBarEdge
                let rtl = window.effectiveUserInterfaceLayoutDirection == .rightToLeft
                if occlusions.isEmpty, bar != .unspecified,
                   (insets.left > insets.right) == ((bar == .leading) != rtl) {
                    value.insets.left = min(insets.left, insets.right)
                    value.insets.right = value.insets.left
                }
            }
            #endif

// MARK: - Programme artwork

/// A programme's art in a fixed 16:9 box, fitted rather than cropped so a
/// poster or a square still sits in the same place as a wide still; the
/// channel's logo stands in when the guide has no art.
struct LiveChannelProgramArtwork: View {
    let artworkURL: URL?
    let channelName: String // l10n:content — provider-supplied channel name
    let logoURL: URL?
    let plozzChannelID: String?
    var plozzChannelMood: LibraryChannelArtworkMood? = nil
    let size: CGSize
    var cornerRadius: CGFloat = 12

    var body: some View {
        ZStack {
            if let artworkURL {
                Color.white.opacity(0.08)
                FallbackAsyncImage(references: [.remote(artworkURL)]) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    logo
                }
            } else {
                logo
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }

    /// With no programme art, the channel's logo tile is the art: its own
    /// backing plate across the whole frame, the logo as large as that allows.
    private var logo: some View {
        ChannelLogoArtwork(
            name: channelName, logoURL: logoURL, size: size,
            cornerRadius: cornerRadius, plozzChannelID: plozzChannelID, plozzChannelMood: plozzChannelMood
        )
    }
}

// MARK: - Info

/// VOD's Info card for the programme on air: art, title, episode line, timing
/// and synopsis.
private struct LiveChannelInfoCard: View {
    let title: String // l10n:content — provider-supplied channel name
    let logoURL: URL?
    let plozzChannelID: String?
    var plozzChannelMood: LibraryChannelArtworkMood? = nil
    let program: LiveChannelProgramInfo?
    /// A stood-up phone: the art stays but shrinks, and the synopsis goes so
    /// the title and timing have room to wrap instead.
    var compact = false
    let diagnosticsEnabled: Bool
    let toggleDiagnostics: () -> Void
    @FocusState.Binding var focus: LiveChannelControl?

    @Environment(\.playerCardMetrics) private var metrics
    @Environment(\.playerControlForeground) private var foreground

    private var artHeight: CGFloat {
        (compact ? metrics.contentHeight * 0.8 : metrics.contentHeight).rounded()
    }

    var body: some View {
        HStack(alignment: .top, spacing: metrics.columnSpacing) {
            if metrics.showsThumbnail {
                LiveChannelProgramArtwork(
                    artworkURL: program?.artworkURL, channelName: title, logoURL: logoURL,
                    plozzChannelID: plozzChannelID,
                    plozzChannelMood: plozzChannelMood,
                    size: CGSize(width: (artHeight * 16 / 9).rounded(), height: artHeight),
                    cornerRadius: PlozzTheme.Metrics.mediumMediaCornerRadius
                )
            }
            VStack(alignment: .leading, spacing: compact ? 4 : 8) {
                Text(program?.title ?? title)
                    .font(metrics.titleFont)
                    .lineLimit(compact ? 2 : 1)
                if let subtitle = program?.subtitle {
                    Text(subtitle)
                        .font(metrics.captionFont)
                        .foregroundStyle(foreground.opacity(0.75))
                        .lineLimit(1)
                }
                if let program {
                    LiveChannelProgramTiming(program: program)
                        .font(metrics.captionFont)
                        .foregroundStyle(foreground.opacity(0.6))
                        .lineLimit(compact ? 2 : 1)
                    if !compact, let description = program.description {
                        Text(description)
                            .font(metrics.bodyFont)
                            .foregroundStyle(foreground.opacity(0.85))
                            .lineLimit(metrics.overviewLineLimit)
                    }
                } else {
                    Text("No guide information for this channel.")
                        .font(metrics.bodyFont)
                        .foregroundStyle(foreground.opacity(0.6))
                }
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: metrics.textColumnMaxWidth, maxHeight: .infinity, alignment: .topLeading)
            Spacer(minLength: 0)
        }
        .padding(metrics.contentPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // VOD's Playback Info spot, bottom-right, in a row that spans the whole
        // card and is its own focus section: a lone button over at the right
        // sits under none of the tabs, so Down from Info found nothing.
        .overlay(alignment: .bottom) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                playbackInfoButton
            }
            .padding(metrics.contentPadding)
            .plozzFocusSection()
        }
        .modifier(PanelGlassBackground(cornerRadius: metrics.panelCornerRadius, mediaGlass: true))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("live-channel-info-panel")
    }
}

extension LiveChannelInfoCard {
    /// VOD's Playback Info toggle (see `InfoPanelView`): the icon alone at rest,
    /// its title revealed by the capsule growing around it on focus.
    fileprivate var playbackInfoButton: some View {
        let isFocused = focus == .playbackInfo
        return Button(action: toggleDiagnostics) {
            HStack(spacing: 8) {
                Image(systemName: "cpu")
                if isFocused {
                    Text("Playback Info").fixedSize().transition(.identity)
                }
            }
            .font(metrics.actionFont)
            .lineLimit(1)
            .animation(.easeOut(duration: 0.2), value: isFocused)
        }
        .buttonStyle(InfoActionButtonStyle(
            focused: isFocused,
            prominent: diagnosticsEnabled,
            hPadding: metrics.actionHPadding,
            vPadding: metrics.actionVPadding
        ))
        .accessibilityLabel("Playback Info")
        .focused($focus, equals: .playbackInfo)
        .accessibilityIdentifier("live-channel-playback-info")
    }
}

/// "9:00 – 10:00 PM · 1 hr · 32 min left", as one `Text` so it can wrap.
private struct LiveChannelProgramTiming: View {
    let program: LiveChannelProgramInfo

    @Environment(\.locale) private var locale

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            text(now: context.date)
                .monospacedDigit()
        }
    }

    private func text(now: Date) -> Text {
        let clock = Date.FormatStyle.dateTime.hour().minute().locale(locale)
        let units = Duration.UnitsFormatStyle(allowedUnits: [.hours, .minutes], width: .abbreviated)
            .locale(locale)
        let remaining = program.end.timeIntervalSince(now)
        let span = Text(verbatim: "\(program.start.formatted(clock)) – \(program.end.formatted(clock)) · "
            + Duration.seconds(program.duration).formatted(units))
        guard now >= program.start, remaining > 60 else { return span }
        return span + Text(verbatim: " · ") + Text(
            "\(Duration.seconds(remaining).formatted(units)) left",
            comment: "Time remaining in the live programme. The argument is a duration such as '32 min'."
        )
    }
}

// MARK: - Timeline

private struct GuideArchiveTimeline: View {
    let model: LiveChannelPlayerModel
    @Binding var scrubRemaining: TimeInterval?
    let canSeek: Bool
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        let duration = model.archiveDuration
        let position = scrubRemaining.map { max(0, duration - $0) } ?? model.archiveDisplayTime
        let elapsed = PlayerControls.timeLabel(position)
        let total = duration > 0 ? PlayerControls.timeLabel(duration) : "--:--"
        HStack {
            Text(verbatim: elapsed)
                .accessibilityIdentifier("archive-elapsed")
            ProgressView(value: duration > 0 ? min(1, max(0, position / duration)) : 0)
                .progressViewStyle(.linear)
                .tint(.white)
                .scaleEffect(x: 1, y: isFocused ? 2 : 1)
            Text(verbatim: total)
                .accessibilityIdentifier("archive-duration")
        }
        .font(.subheadline.monospacedDigit())
        .foregroundStyle(.white)
        .frame(minHeight: 44)
    }
}

/// The live stand-in for VOD's scrub bar, measuring the programme instead of a
/// file. Mobile uses fill-only progress; tvOS retains its playhead.
///
/// The faint fill is what has aired so far (VOD's buffered fill); the bright
/// fill (and tvOS playhead) is what is on screen, which trails it while paused or
/// time-shifted. The label riding the playhead is the clock time of the picture
/// on screen. Without guide data the bar is simply full at the live edge.
struct LiveChannelTimeline: View {
    let program: LiveChannelProgramInfo?
    /// Programmes before `program`, for a rewind window that reaches past its start.
    let earlierPrograms: [LiveChannelProgramInfo]
    /// How far back the stream can be rewound; nil without a usable window.
    let seekWindowSeconds: TimeInterval?
    let behindLiveSeconds: TimeInterval
    let isAtLiveEdge: Bool
    let isPaused: Bool
    /// The card is up: keep the bar in its focused shape while it travels
    /// (see `ScrubBar`), whatever holds focus.
    let holdsFocusedShape: Bool
    let followsRemotePan: Bool
    /// A swipe or drag in progress: where it would land, in seconds behind live.
    @Binding var scrubBehind: TimeInterval?
    /// The frame there, when one has loaded.
    var scrubThumbnail: CGImage?
    /// Scrubbing shows the preview box at once, as VOD does, filled when a frame lands.
    var showsScrubThumbnail = false
    var previewAvailableSize: CGSize = .zero
    /// Touch: a drag along the bar seeks through the window.
    var seekToBehindLive: ((TimeInterval) -> Void)?

    @Environment(\.locale) private var locale
    /// The timeline's own button's focus: a `Button` label sees it natively.
    @Environment(\.isFocused) private var isFocused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var currentLabelWidth: CGFloat = 0
    @State private var viewport: LiveChannelTimelineLayout.Viewport?
    @State private var scrubClock: Date?

    private var focused: Bool { isFocused || holdsFocusedShape }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            content(now: context.date)
        }
    }

    private func content(now: Date) -> some View {
        // A scrub shows where it would land, as VOD's playhead follows the finger.
        let behind = scrubBehind.map { min($0, seekWindowSeconds ?? $0) } ?? behindLiveSeconds
        let clockNow = scrubBehind == nil ? now : scrubClock ?? now
        let minimumViewportDuration: TimeInterval = 3 * 60
        let onScreen = clockNow.addingTimeInterval(-behind)
        let layout = LiveChannelTimelineLayout(
            now: clockNow, program: program, earlierPrograms: earlierPrograms,
            seekWindowSeconds: seekWindowSeconds, behindLiveSeconds: behind, preserving: viewport,
            minimumViewportDuration: minimumViewportDuration
        )
        return VStack(spacing: Self.rowSpacing) {
            bar(layout)
                .frame(height: Self.barRowHeight)
            labels(layout, onScreen: onScreen)
                .frame(height: Self.labelRowHeight)
        }
        .animation(followsRemotePan || reduceMotion ? nil : .easeOut(duration: 0.16), value: layout)
        .onChange(of: layout.viewport, initial: true) { _, next in viewport = next }
        .onChange(of: scrubBehind != nil) { _, previewing in
            scrubClock = previewing ? now : nil
        }
        // The bar and its time row together: about VOD's 44pt touch target,
        // where the bar alone is too thin to catch without aiming.
        .modifier(LiveChannelTimelineDrag(
            layout: layout, now: now, windowSeconds: seekWindowSeconds,
            preview: $scrubBehind, seek: seekToBehindLive
        ))
    }


    // Touch has no focused shape to make room for, and VOD's touch bar is a
    // slim line with small times, so the phone gets the compact row.
    private static let rowSpacing: CGFloat = 8
    private static let barRowHeight: CGFloat = 44
    private static let labelRowHeight: CGFloat = 30
    private static let restingBarHeight: CGFloat = 12
    private static let restingKnobHeight: CGFloat = 12
    private static let scrubbingKnobWidth: CGFloat = 8
    private static let scrubbingKnobHeight: CGFloat = 40
    private static let pauseGlyphSize: CGFloat = 24
    private static let pauseGlyphOffset: CGFloat = 40
    private static let timeFont: Font = .callout.weight(.semibold)

    /// With a rewind window the faint fill is the window itself (VOD's buffered
    /// fill: what can be reached), and the bright fill runs from its start to
    /// the picture on screen. Without one only the faint aired span shows.
    /// Programme boundaries split the bar into sections.
    private func bar(_ layout: LiveChannelTimelineLayout) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let knobX = width * CGFloat(layout.playing)
            // Scrubbing takes VOD's touched shape on touch (`PlayerTouchScrubBar`)
            // and its focused shape with a lifted knob on the remote.
            let scrubbing = scrubBehind != nil
            let barHeight: CGFloat = focused || scrubbing ? 20 : Self.restingBarHeight
            let fillStart = width * CGFloat(layout.seekableStart ?? 0)
            let knobWidth: CGFloat = scrubbing ? Self.scrubbingKnobWidth : focused ? 8 : 4
            let knobHeight: CGFloat = scrubbing ? Self.scrubbingKnobHeight
                : focused ? 32 : Self.restingKnobHeight
            ZStack(alignment: .leading) {
                ZStack(alignment: .leading) {
                    PlayerScrubTrackSurface(height: barHeight)
                    Rectangle()
                        .fill(Color.white.opacity(layout.seekableStart == nil ? 0.14 : 0.24))
                        .frame(width: max(0, width * CGFloat(layout.aired) - fillStart), height: barHeight)
                        .offset(x: fillStart)
                    // The bright fill means "you can go here": without a rewind
                    // window only the faint aired span shows.
                    if layout.seekableStart != nil {
                        Rectangle()
                            .fill(Color.white.opacity(scrubbing ? 0.9 : focused ? 0.62 : 0.32))
                            .frame(width: max(0, knobX - fillStart), height: barHeight)
                            .offset(x: fillStart)
                    }
                }
                .mask {
                    LiveChannelProgrammeTrack(
                        ranges: layout.maskRanges, height: barHeight, restingHeight: Self.restingBarHeight
                    )
                    .equatable()
                }
                if layout.showsOldestPoint {
                    Capsule()
                        .fill(.white)
                        .frame(width: 3, height: barHeight)
                        .offset(x: min(fillStart, max(0, width - 3)))
                        .shadow(radius: 1)
                        .accessibilityHidden(true)
                }
                if scrubbing, showsScrubThumbnail {
                    LiveChannelScrubThumbnail(
                        image: scrubThumbnail, knobX: knobX, barWidth: width,
                        availableSize: previewAvailableSize
                    )
                        .transition(.opacity)
                }
                RoundedRectangle(cornerRadius: focused || scrubbing ? knobWidth / 2 : 0, style: .continuous)
                    .fill(Color.white)
                    .frame(width: knobWidth, height: knobHeight)
                    .offset(x: knobX - knobWidth / 2)
                    .shadow(radius: 4)
            }
            .frame(maxHeight: .infinity, alignment: .center)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: focused)
        }
    }

    /// VOD's timeline labels: the current label rides the playhead and the ends
    /// give way to it rather than colliding.
    private func labels(_ layout: LiveChannelTimelineLayout, onScreen: Date) -> some View {
        let playing = layout.playing
        let start = program == nil && seekWindowSeconds == nil ? nil : clock(layout.start)
        let end = program.map { _ in clock(layout.end) }
        let startWidth = start.map(PlayerControls.measuredTimeWidth) ?? 0
        let endWidth = end.map(PlayerControls.measuredTimeWidth) ?? 0
        return GeometryReader { geometry in
            let width = geometry.size.width
            let midY = geometry.size.height / 2
            let half = currentLabelWidth / 2
            // The pause glyph hangs off the label's trailing edge; keep it on screen.
            let trailingReach = half + (isPaused ? Self.pauseGlyphOffset + Self.pauseGlyphSize * 0.6 : 0)
            let centerX = min(max(width * CGFloat(playing), half), max(half, width - trailingReach))
            let gap: CGFloat = 16
            let startHidden = centerX - half - gap <= startWidth
            let endHidden = centerX + trailingReach + gap >= width - endWidth

            if let start {
                timeText(start, opacity: 0.7)
                    .opacity(startHidden ? 0 : 1)
                    .frame(width: width, alignment: .leading)
                    .position(x: width / 2, y: midY)
            }
            if let end {
                timeText(end, opacity: 0.7)
                    .opacity(endHidden ? 0 : 1)
                    .frame(width: width, alignment: .trailing)
                    .position(x: width / 2, y: midY)
            }
            timeText(clock(onScreen), opacity: 1)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { currentLabelWidth = $0 }
                .overlay(alignment: .trailing) {
                    if isPaused {
                        Image(systemName: "pause.circle.fill")
                            .font(.system(size: Self.pauseGlyphSize))
                            .foregroundStyle(.white)
                            .offset(x: Self.pauseGlyphOffset)
                    }
                }
                .position(x: centerX, y: midY)
        }
    }

    private func clock(_ date: Date) -> String { // l10n:content — locale-formatted time
        date.formatted(.dateTime.hour().minute().locale(locale))
    }

    private func timeText(_ text: String, opacity: Double) -> some View {
        Text(verbatim: text)
            .monospacedDigit()
            .font(Self.timeFont)
            .foregroundStyle(.white.opacity(opacity))
            .fixedSize()
            .shadow(radius: 3)
    }
}


/// The scrub preview floating above the playhead, in VOD's frame (`ScrubBar`):
/// glass-bordered on 26, kept on the bar's span, centred on the playhead.
private struct LiveChannelScrubThumbnail: View {
    /// nil until the first frame lands: the box shows empty, as VOD's does.
    let image: CGImage?
    let knobX: CGFloat
    let barWidth: CGFloat
    var availableSize: CGSize = .zero
    @Environment(\.plozzReduceTransparency) private var reduceTransparency

    private static let width: CGFloat = 483
    private static let border: CGFloat = 12
    private static let corner: CGFloat = 18
    private static let lift: CGFloat = 34

    var body: some View {
        let aspect = image.map { $0.height > 0 ? CGFloat($0.width) / CGFloat($0.height) : 16.0 / 9.0 } ?? 16.0 / 9.0
        let height = Self.width / aspect
        let visualWidth = Self.width + 2 * Self.border
        let half = visualWidth / 2
        let x = min(max(knobX, half), max(half, barWidth - half))
        let content = ZStack {
            Rectangle().fill(.black.opacity(0.55))
            if let image {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .interpolation(.medium)
                    .aspectRatio(contentMode: .fill)
            }
        }
        .frame(width: Self.width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: Self.corner, style: .continuous))
        Group {
            if #available(iOS 26.0, tvOS 26.0, *), !reduceTransparency {
                content
                    .padding(Self.border)
                    .background {
                        PlayerNativeGlassSurface(RoundedRectangle(
                            cornerRadius: Self.corner + Self.border, style: .continuous
                        ))
                    }
            } else {
                content.overlay(
                    RoundedRectangle(cornerRadius: Self.corner, style: .continuous)
                        .stroke(.white.opacity(0.85), lineWidth: Self.border)
                )
            }
        }
        .position(x: x, y: -(Self.lift + height / 2))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Touch: dragging along the timeline seeks through the window, landing where
/// the finger lifts. Reaching past the live edge lands on it.
private struct LiveChannelTimelineDrag: ViewModifier {
    let layout: LiveChannelTimelineLayout
    let now: Date
    let windowSeconds: TimeInterval?
    @Binding var preview: TimeInterval?
    let seek: ((TimeInterval) -> Void)?
    @GestureState private var isDragging = false

    func body(content: Content) -> some View {
        content
    }

    /// Seconds behind live under the finger: the layout's clock at that point,
    /// kept inside the window (the bar can show earlier, unreachable programmes).
    private func behind(at x: CGFloat, width: CGFloat) -> TimeInterval? {
        guard width > 0 else { return nil }
        let fraction = min(max(x / width, 0), 1)
        let span = layout.end.timeIntervalSince(layout.start)
        let target = layout.start.addingTimeInterval(span * Double(fraction))
        let behind = max(0, now.timeIntervalSince(target))
        return windowSeconds.map { min(behind, $0) } ?? behind
    }
}

/// The timeline's track cut into one rounded section per programme, the way
/// `PlayerSkipMarkerTrack` cuts VOD's bar at skip markers.
private struct LiveChannelProgrammeTrack: View, Equatable {
    let ranges: [Range<Double>]
    let height: CGFloat
    var minimumSectionWidth: CGFloat = 0
    var restingHeight: CGFloat? = nil

    var body: some View {
        Canvas { context, size in
            let mask = SkipMarkerTrackLayout.maskPath(
                ranges: ranges, size: size, minimumSectionWidth: minimumSectionWidth,
                restingHeight: restingHeight
            )
            context.fill(mask, with: .color(.white))
        }
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The timeline is the whole control; focus shows as the bar's own focused
/// shape, exactly like the scrub bar, rather than a system halo around it.
private struct LiveChannelTimelineButtonStyle: ButtonStyle {
    let focusChanged: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        FocusReporting(focusChanged: focusChanged) { configuration.label.contentShape(Rectangle()) }
    }
}

/// Calls back whenever the enclosing focusable's native focus changes.
private struct FocusReporting<Content: View>: View {
    let focusChanged: (Bool) -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        content().onChange(of: isFocused, initial: true) { _, focused in focusChanged(focused) }
    }
}

/// The status beside the channel logo, as Apple's players draw it: a red LIVE
/// pill at the live edge, grey once behind it (or paused).
private struct LiveChannelStatusPill: View {
    let status: LocalizedStringResource
    let isLive: Bool
    var compact = false

    var body: some View {
        Text(status)
            .font(.caption2.weight(.heavy))
            .tracking(0.6)
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 6 : 10)
            .padding(.vertical, compact ? 2 : 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isLive ? Color(uiColor: .systemRed) : Color.gray.opacity(0.75))
            )
            .animation(.easeInOut(duration: 0.2), value: isLive)
    }
}

// MARK: - Track menus

enum LiveChannelTrackMenuKind: Hashable {
    case audio, subtitles, playback

    var title: LocalizedStringResource {
        switch self {
        case .playback: "Playback"
        case .audio:
            LocalizedStringResource(
                "player.category.audio", defaultValue: "Audio",
                comment: "Tab in the in-player options panel listing audio tracks."
            )
        case .subtitles:
            LocalizedStringResource(
                "player.category.subtitles", defaultValue: "Subtitles",
                comment: "Tab in the in-player options panel listing subtitle tracks."
            )
        }
    }

    var icon: String {
        switch self {
        case .playback: "slider.horizontal.3"
        case .audio: "waveform"
        case .subtitles: "captions.bubble"
        }
    }

    var control: LiveChannelControl {
        switch self {
        case .playback: .playback
        case .audio: .audio
        case .subtitles: .subtitles
        }
    }

    /// The VOD options panel's menu for this kind.
    var category: PlayerControls.Category {
        switch self {
        case .playback: .playback
        case .audio: .audio
        case .subtitles: .subtitles
        }
    }
}

/// VOD's floating options panel — the same glass, header and menu rows — for
/// the two track lists a live channel offers.
private struct LiveChannelTrackPanel: View {
    let kind: LiveChannelTrackMenuKind
    let model: LiveChannelPlayerModel
    @FocusState.Binding var focus: LiveChannelControl?
    let onSelect: () -> Void

    @Environment(\.themePalette) private var palette

    private struct Row: Identifiable {
        let id: Int
        let title: Text
        let isSelected: Bool
        let select: () -> Void
    }

    static func selectedRow(kind: LiveChannelTrackMenuKind, model: LiveChannelPlayerModel) -> Int {
        switch kind {
        case .playback: model.videoZoom.settings.mode.rawValue
        case .audio:
            model.audioTracks.firstIndex { $0.id == model.selectedAudioID } ?? 0
        case .subtitles:
            model.subtitleTracks.firstIndex { $0.id == model.selectedSubtitleID }.map { $0 + 1 } ?? 0
        }
    }

    private var rows: [Row] {
        switch kind {
        case .playback:
            return model.videoZoom.availableModes.map { mode in
                Row(id: mode.rawValue, title: Text(mode.menuTitle), isSelected: model.videoZoom.settings.mode == mode) {
                    model.videoZoom.settings.mode = mode
                }
            }
        case .audio:
            // Always one row, so the menu has somewhere for focus to land even
            // when the stream carries a single, unlabelled audio track.
            guard !model.audioTracks.isEmpty else {
                return [Row(
                    id: 0,
                    title: Text("Default audio", comment: "Audio menu row shown when the live stream has one unnamed audio track."),
                    isSelected: true
                ) {}]
            }
            return model.audioTracks.enumerated().map { index, track in
                Row(id: index, title: Text(verbatim: track.displayTitle), isSelected: model.selectedAudioID == track.id) {
                    model.selectAudio(track)
                }
            }
        case .subtitles:
            let off = Row(
                id: 0, title: Text("Off", comment: "Subtitle menu row that turns subtitles off."),
                isSelected: model.selectedSubtitleID == nil
            ) { model.selectSubtitle(nil) }
            return [off] + model.subtitleTracks.enumerated().map { index, track in
                Row(id: index + 1, title: Text(verbatim: track.displayTitle), isSelected: model.selectedSubtitleID == track.id) {
                    model.selectSubtitle(track)
                }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(kind.title)
                .font(.headline)
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 18)
                .padding(.top, 18)
            let rows = rows
            if rows.count > Self.rowsBeforeScrolling {
                ScrollView { rowStack(rows) }
                    .frame(height: Self.scrollingHeight)
            } else {
                rowStack(rows)
            }
        }
        .padding(.bottom, 14)
        .padding(.horizontal, 14)
        .frame(width: Self.width, alignment: .leading)
        .modifier(PanelGlassBackground())
        .plozzFocusSection()
    }

    private func rowStack(_ rows: [Row]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(rows) { row in
                Button {
                    row.select()
                    onSelect()
                } label: {
                    HStack(spacing: 10) {
                        row.title
                            .font(.body)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        if row.isSelected {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .playerMenuRowMark(isSelected: true, accent: palette.accent)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlayerMenuRowButtonStyle())
                .focusEffectDisabled()
                .focused($focus, equals: .trackRow(row.id))
            }
        }
    }

    private static let rowsBeforeScrolling = 7
    private static let width: CGFloat = 520
    private static let scrollingHeight: CGFloat = 440
}

// MARK: - On Now

/// The On Now card: what else is airing, laid out like the Cast tab — a row of
/// cards floating over the video, each the programme's art and its title.
struct LiveChannelOnNowPanel: View {
    let items: [LiveChannelOnNowItem]
    let currentChannelID: String
    @FocusState.Binding var focus: LiveChannelControl?
    let isCardOpen: Bool
    let select: (LiveChannelOnNowItem) -> Void

    @Environment(\.playerCardMetrics) private var metrics
    @Environment(\.playerControlForeground) private var foreground

    var body: some View {
        if items.isEmpty {
            Text("Nothing else is on right now.")
                .font(metrics.bodyFont)
                .foregroundStyle(foreground.opacity(0.7))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { PlayerOverVideoSurface(cornerRadius: metrics.panelCornerRadius, mediaGlass: true) }
                .accessibilityIdentifier("live-channel-on-now-empty")
        } else {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                row(now: context.date)
            }
        }
    }

    private func row(now: Date) -> some View {
        // One shape for the whole row: a second line is reserved only when some
        // card has one, so a lineup without guide data gets taller art instead.
        let reservesDetailLine = items.contains { LiveChannelOnNowCard.detail(for: $0, now: now) != nil }
        return ScrollView(.horizontal, showsIndicators: false) {
            // Not lazy, for the reason the cast row isn't: a bounded row, and
            // focus must be able to target any card.
            HStack(spacing: metrics.columnSpacing) {
                ForEach(items) { item in
                    Button { select(item) } label: {
                        LiveChannelOnNowCard(
                            item: item, isCurrent: item.channelID == currentChannelID, now: now,
                            reservesDetailLine: reservesDetailLine
                        )
                    }
                    .buttonStyle(LiveChannelCardButtonStyle(cornerRadius: metrics.panelCornerRadius))
                    .disabled(!isCardOpen)
                    .focused($focus, equals: .onNowItem(item.id))
                    .accessibilityIdentifier("live-channel-on-now-\(item.channelID)")
                }
            }
            .scrollTargetLayout()
            // As the Cast row: flush with the panel's leading edge, and no
            // vertical inset, so each card is the full height of the Info card
            // it stands in for.
            .padding(.trailing, metrics.contentPadding)
        }
        .fittingSpecialtyMediaRail(spacing: metrics.columnSpacing)
        .scrollTargetBehavior(.viewAligned)
        .playerMediaRailClip(clearance: metrics.contentPadding)
    }
}

/// `PlayerOverVideoCardStyle` driven by the card's own native focus.
private struct LiveChannelCardButtonStyle: ButtonStyle {
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        CardBody(configuration: configuration, cornerRadius: cornerRadius)
    }

    private struct CardBody: View {
        let configuration: ButtonStyle.Configuration
        let cornerRadius: CGFloat
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            // The Cast cards' lift: small cards in a row barely register the
            // gentler default.
            PlayerOverVideoCardStyle(focused: isFocused, cornerRadius: cornerRadius, focusScale: 1.10, mediaGlass: true)
                .makeBody(configuration: configuration)
        }
    }
}

struct LiveChannelOnNowCard: View {
    let item: LiveChannelOnNowItem
    let isCurrent: Bool
    let now: Date
    /// Whether the row keeps room for a second line under the title.
    let reservesDetailLine: Bool

    @Environment(\.playerCardMetrics) private var metrics
    @Environment(\.playerControlForeground) private var foreground
    @Environment(\.isFocused) private var focused
    @Environment(\.specialtyMediaRailViewport) private var viewport

    private static let spacing: CGFloat = 10
    private static let progressHeight: CGFloat = 6

    private var inset: CGFloat { metrics.contentPadding }

    /// Everything under the art, so the art takes exactly what is left of the
    /// card's fixed height.
    private var textHeight: CGFloat {
        guard reservesDetailLine else { return (metrics.castNameSize * 1.25).rounded(.up) }
        return ((metrics.castNameSize + metrics.castRoleSize) * 1.25).rounded(.up) + 3
    }

    /// Player insets and corners stay independent of browsing-card density.
    private var maximumArtHeight: CGFloat {
        max(40, (metrics.cardHeight - inset * 2 - textHeight - Self.spacing).rounded())
    }

    private var artCornerRadius: CGFloat { max(8, metrics.panelCornerRadius - inset) }

    private var artWidth: CGFloat {
        let preferred = (maximumArtHeight * 16 / 9).rounded() + 2 * inset
        return max(1, viewport.slot(preferred: preferred, sideMargin: inset, rounding: .up) - 2 * inset)
    }
    private var artHeight: CGFloat { artWidth * 9 / 16 }

    /// The programme leads and the channel it's on follows, as the guide lists
    /// them. A channel with no guide data, or whose guide only repeats its own
    /// name, is named once.
    private var headline: String { item.program?.title ?? item.channelName }

    /// The line under the title: the channel when a programme leads, else the
    /// programme's episode line or time left; nil when there's nothing to add.
    static func detail(for item: LiveChannelOnNowItem, now: Date) -> Text? {
        guard let program = item.program else { return nil }
        if program.title.caseInsensitiveCompare(item.channelName) != .orderedSame {
            return Text(verbatim: item.channelName)
        }
        if let subtitle = program.subtitle { return Text(verbatim: subtitle) }
        let remaining = program.end.timeIntervalSince(now)
        guard now >= program.start, remaining > 60 else { return nil }
        let units = Duration.UnitsFormatStyle(allowedUnits: [.hours, .minutes], width: .abbreviated)
        return Text(
            "\(Duration.seconds(remaining).formatted(units)) left",
            comment: "Time remaining in the live programme. The argument is a duration such as '32 min'."
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            artwork
                .overlay { progressOverlay }
                .overlay(alignment: .topLeading) { watchingBadge }
            VStack(alignment: .leading, spacing: 3) {
                MarqueeText(text: headline, font: metrics.castNameFont, isFocused: focused)
                    .foregroundStyle(foreground)
                if let detail = Self.detail(for: item, now: now) {
                    detail
                        .font(metrics.castRoleFont)
                        .foregroundStyle(foreground.opacity(0.6))
                        .lineLimit(1)
                }
            }
        }
        .padding(inset)
        .frame(width: artWidth + inset * 2, height: metrics.cardHeight, alignment: .topLeading)
    }

    /// The channel being watched, marked on its art rather than taking a line
    /// of the caption.
    @ViewBuilder
    private var watchingBadge: some View {
        if isCurrent {
            Label {
                Text("Watching")
            } icon: {
                Image(systemName: "play.fill")
            }
            .font(metrics.castRoleFont.weight(.semibold))
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            // A capsule: the corner radius clamps to half its height.
            .modifier(PanelGlassBackground(cornerRadius: 999))
            // Concentric with the art's corner.
            .padding(max(8, artCornerRadius / 2))
        }
    }

    /// The programme's progress across the bottom of its art, as a VOD
    /// poster's watch progress: the same scrim, the same white capsule.
    @ViewBuilder
    private var progressOverlay: some View {
        if let program = item.program {
            // Concentric with the art's rounded corner, as `PosterCardView`.
            let inset = max(artCornerRadius - Self.progressHeight / 2, 8)
            let fraction = CGFloat(program.progress(at: now))
            ZStack(alignment: .bottom) {
                MediaArtworkChromeScrim(top: false, bottom: true)
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous)
                            .fill(PlozzMediaChrome.track(isFocused: focused))
                        Capsule(style: .continuous)
                            .fill(PlozzMediaChrome.foreground(isFocused: focused))
                            .frame(width: max(Self.progressHeight, geometry.size.width * fraction))
                            .shadow(color: .black.opacity(0.35), radius: Self.progressHeight * 0.25)
                    }
                }
                .frame(height: Self.progressHeight)
                .padding(.horizontal, inset)
                .padding(.bottom, inset)
            }
            .clipShape(RoundedRectangle(cornerRadius: artCornerRadius, style: .continuous))
            .allowsHitTesting(false)
        }
    }

    private var artwork: some View {
        LiveChannelProgramArtwork(
            artworkURL: item.program?.artworkURL, channelName: item.channelName, logoURL: item.logoURL,
            plozzChannelID: item.plozzChannelID, plozzChannelMood: item.plozzChannelMood,
            size: CGSize(width: artWidth, height: artHeight),
            cornerRadius: artCornerRadius
        )
    }
}
#endif
