#if canImport(SwiftUI)
import SwiftUI
import CoreModels
import Observation

/// A provider-neutral action that can share the compact overflow panel with
/// server/version choices.
public struct PlaybackSourceMenuAction: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: LocalizedStringResource
    public let systemImage: String

    public init(id: String, title: LocalizedStringResource, systemImage: String) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
    }

    // `LocalizedStringResource` is Equatable but NOT Hashable, so the synthesized
    // conformance no longer compiles once `title` is localized. Hashing on `id`
    // alone is the right answer regardless: identity must not depend on displayed
    // text, or an action's identity would change with the user's language.
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Keep this owner above adaptive action rows so relayout cannot dismiss a menu.
@MainActor @Observable
public final class PlaybackSourceMenuState {
    public var isPresented = false
    var page = PlaybackSourceMenuButtonPage.root
    var triggerFrame: CGRect = .zero
    var actions: [PlaybackSourceMenuAction] = []

    public init() {}

    public func open(from frame: CGRect, actions: [PlaybackSourceMenuAction] = []) {
        guard !isPresented else { return }
        triggerFrame = frame
        self.actions = actions
        page = .root
        isPresented = true
    }
}

public struct PlaybackSourceMenuTrigger<Label: View>: View {
    let state: PlaybackSourceMenuState
    let actions: [PlaybackSourceMenuAction]
    let label: Label
    @State private var frame: CGRect = .zero

    public init(
        state: PlaybackSourceMenuState,
        actions: [PlaybackSourceMenuAction] = [],
        @ViewBuilder label: () -> Label
    ) {
        self.state = state
        self.actions = actions
        self.label = label()
    }

    public var body: some View {
        Button { state.open(from: frame, actions: actions) } label: { label }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
    }
}

public extension View {
    func playbackSourceMenu(
        state: PlaybackSourceMenuState,
        sources: [MediaSourceRef], selectedSourceID: String?,
        offlineSourceAccountIDs: Set<String> = [],
        versions: [MediaVersion], selectedVersionID: String?,
        loadVersions: MediaVersionInventoryLoader? = nil,
        onSelectSource: @escaping (String) -> Void,
        onSelectVersion: @escaping (String) -> Void,
        onPerformAction: @escaping (String) -> Void = { _ in },
        onDismiss: @escaping () -> Void = {}
    ) -> some View {
        modifier(PlaybackSourceMenuPresentation(
            sources: sources, selectedSourceID: selectedSourceID,
            offlineSourceAccountIDs: offlineSourceAccountIDs,
            versions: versions, selectedVersionID: selectedVersionID,
            loadVersions: loadVersions,
            onSelectSource: onSelectSource, onSelectVersion: onSelectVersion,
            onPerformAction: onPerformAction, onDismiss: onDismiss, state: state
        ))
    }
}

/// Standalone source selector. Adaptive rows use a trigger and a stable owner instead.
public struct PlaybackSourceMenuButton<Label: View>: View {
    private let sources: [MediaSourceRef]
    private let selectedSourceID: String?
    /// Accounts that are currently offline / unreachable — shown greyed with an
    /// "Offline" tag and not selectable.
    private let offlineSourceAccountIDs: Set<String>
    private let versions: [MediaVersion]
    private let selectedVersionID: String?
    private let loadVersions: MediaVersionInventoryLoader?
    private let actions: [PlaybackSourceMenuAction]
    private let onSelectSource: (String) -> Void
    private let onSelectVersion: (String) -> Void
    private let onPerformAction: (String) -> Void
    private let onDismiss: () -> Void
    private let label: Label

    @State private var state = PlaybackSourceMenuState()

    public init(
        sources: [MediaSourceRef],
        selectedSourceID: String?,
        offlineSourceAccountIDs: Set<String> = [],
        versions: [MediaVersion],
        selectedVersionID: String?,
        loadVersions: MediaVersionInventoryLoader? = nil,
        actions: [PlaybackSourceMenuAction] = [],
        onSelectSource: @escaping (String) -> Void,
        onSelectVersion: @escaping (String) -> Void,
        onPerformAction: @escaping (String) -> Void = { _ in },
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder label: () -> Label
    ) {
        self.sources = sources
        self.selectedSourceID = selectedSourceID
        self.offlineSourceAccountIDs = offlineSourceAccountIDs
        self.versions = versions
        self.selectedVersionID = selectedVersionID
        self.loadVersions = loadVersions
        self.actions = actions
        self.onSelectSource = onSelectSource
        self.onSelectVersion = onSelectVersion
        self.onPerformAction = onPerformAction
        self.onDismiss = onDismiss
        self.label = label()
    }

    public var body: some View {
        PlaybackSourceMenuTrigger(state: state, actions: actions) { label }
            .playbackSourceMenu(
                state: state, sources: sources, selectedSourceID: selectedSourceID,
                offlineSourceAccountIDs: offlineSourceAccountIDs,
                versions: versions, selectedVersionID: selectedVersionID,
                loadVersions: loadVersions,
                onSelectSource: onSelectSource, onSelectVersion: onSelectVersion,
                onPerformAction: onPerformAction, onDismiss: onDismiss
            )
    }
}

private struct PlaybackSourceMenuPresentation: ViewModifier {
    let sources: [MediaSourceRef]
    let selectedSourceID: String?
    let offlineSourceAccountIDs: Set<String>
    let versions: [MediaVersion]
    let selectedVersionID: String?
    let loadVersions: MediaVersionInventoryLoader?
    let onSelectSource: (String) -> Void
    let onSelectVersion: (String) -> Void
    let onPerformAction: (String) -> Void
    let onDismiss: () -> Void
    @Bindable var state: PlaybackSourceMenuState
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .plozzFullScreenCover(isPresented: $state.isPresented, onDismiss: onDismiss) {
                tvOSPresentation
            }
            // Kill the cover's own bottom-up slide: this is a menu anchored to a
            // button, not a drawer. The panel fades/scales in from the trigger
            // instead (see `iosPresentation`).
            .transaction(value: state.isPresented) { $0.disablesAnimations = true }
    }


    private var tvOSPresentation: some View {
        GeometryReader { geometry in
            let margin: CGFloat = 32
            let width = min(PlaybackSourceMenuMetrics.panelWidth(for: state.page),
                            max(0, geometry.size.width - margin * 2))
            let height = min(panelHeight, max(0, geometry.size.height - margin * 2))
            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.001)
                    .contentShape(Rectangle())
                    .onTapGesture { state.isPresented = false }

                panel(maxHeight: height, maxWidth: width)
                    .offset(
                        x: min(max(margin, state.triggerFrame.minX), geometry.size.width - width - margin),
                        y: min(max(margin, state.triggerFrame.minY - height - 12),
                               geometry.size.height - height - margin)
                    )
            }
        }
        .ignoresSafeArea()
        .presentationBackground(.clear)
    }

    private func panel(maxHeight: CGFloat = 620, maxWidth: CGFloat = 800) -> some View {
        PlaybackSourceMenuPanel(
            page: $state.page,
            maxHeight: maxHeight,
            maxWidth: maxWidth,
            sources: sources,
            selectedSourceID: selectedSourceID,
            offlineSourceAccountIDs: offlineSourceAccountIDs,
            versions: versions,
            selectedVersionID: selectedVersionID,
            loadVersions: loadVersions,
            actions: state.actions,
            onSelectSource: { id in
                onSelectSource(id)
                state.isPresented = false
            },
            onSelectVersion: { id in
                onSelectVersion(id)
                state.isPresented = false
            },
            onPerformAction: { id in
                onPerformAction(id)
                state.isPresented = false
            }
        )
        .onExitCommand {
            handleExit()
        }
    }

    private var panelHeight: CGFloat {
        PlaybackSourceMenuMetrics.panelHeight(
            page: state.page,
            sourceCount: sources.count,
            versionCount: versions.count,
            actionCount: state.actions.count
        )
    }

    private func handleExit() {
        if state.page != .root {
            withAnimation(.easeInOut(duration: 0.28)) {
                state.page = .root
            }
        } else {
            state.isPresented = false
        }
    }
}

struct PlaybackSourceMenuPanel: View {
    @Binding var page: PlaybackSourceMenuButtonPage
    /// Ceiling imposed by the room available on the trigger's chosen side.
    /// Past this the rows scroll rather than the panel running off screen.
    var maxHeight: CGFloat = 820
    var maxWidth: CGFloat = 800
    let sources: [MediaSourceRef]
    let selectedSourceID: String?
    var offlineSourceAccountIDs: Set<String> = []
    let versions: [MediaVersion]
    let selectedVersionID: String?
    var loadVersions: MediaVersionInventoryLoader? = nil
    let actions: [PlaybackSourceMenuAction]
    let onSelectSource: (String) -> Void
    let onSelectVersion: (String) -> Void
    let onPerformAction: (String) -> Void

    @Namespace private var panelFocusScope
    @Environment(\.locale) private var locale
    @Environment(\.resetFocus) private var resetFocus
    @FocusState private var focusedRowID: String?
    var body: some View {
        panelContent
            .frame(width: min(PlaybackSourceMenuMetrics.panelWidth(for: page), maxWidth))
            .frame(height: min(panelHeight, maxHeight), alignment: .top)
            // Page content swaps immediately; only the glass container morphs.
            .animation(nil, value: page)
            // tvOS presents the panel bare inside a full-screen cover, so it has
            // to draw its own glass surface.
            .plozzGlassPanel(cornerRadius: 32, scrimOpacity: 0.08)
            .focusScope(panelFocusScope)
            .focusSection()
            .defaultFocus($focusedRowID, initialRowID)
            .onAppear { focusFirstRow() }
            .onChange(of: page) { _, _ in focusFirstRow() }
            .onChange(of: versions.map(\.id)) { _, _ in focusFirstRow() }
    }

    @ViewBuilder
    private var panelContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if page != .root {
                header(for: page)
            }
            ScrollView {
                LazyVStack(spacing: 8) { rows(for: page) }
                    .padding(14)
            }
            .scrollIndicators(.hidden)
            // A shorter page must not inherit the outgoing page's native offset.
            .id(page)
        }
    }


    @ViewBuilder
    private func rows(for pageValue: PlaybackSourceMenuButtonPage) -> some View {
        switch pageValue {
        case .root:
            rootRows
        case .servers:
            serverRows
        case .versions:
            versionRows
        }
    }

    @ViewBuilder
    private func header(for pageValue: PlaybackSourceMenuButtonPage) -> some View {
        HStack(spacing: 12) {
            if pageValue != .root {
                Button {
                    navigate(to: .root)
                } label: {
                    Image(systemName: "chevron.backward")
                        .accessibilityLabel("Back")
                }
                .buttonStyle(PlozzPanelHeaderButtonStyle())
                .focusEffectDisabled()
                .focused($focusedRowID, equals: "header.back")
            }
            Text(pageValue == .servers ? "Servers" : versions.contains(where: \.isExternalSource) ? "Sources" : "Versions")
                .font(.headline.weight(.semibold))
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }

    @ViewBuilder
    private var rootRows: some View {
        let hasServer = sources.count > 1
        let hasVersion = versions.count > 1
        if hasServer {
            drillInRow(
                id: "root.servers",
                title: "Server",
                detail: selectedSource.map { Text(verbatim: $0.displayName) }
                    ?? Text("Choose a server", comment: "Placeholder shown in Settings when no server is selected yet."),
                destination: .servers
            ) {
                // Carry the active server's provider brand up to the summary row
                // so the collapsed menu already says "this is a legacy media server server"
                // — the same mark you'd see one level deeper in the list.
                if let provider = selectedSource?.providerKind {
                    ProviderBrandMark(
                        provider: provider,
                        size: providerMarkSize,
                        showsBackground: false
                    )
                } else {
                    Image(systemName: "server.rack")
                        .frame(width: providerMarkSize)
                        .settingsRowIcon()
                }
            }
        }
        if hasVersion {
            drillInRow(
                id: "root.versions",
                title: versions.contains(where: \.isExternalSource) ? "Source" : "Version",
                detail: PlaybackSourceMenuVersionSummary(
                    version: selectedVersion,
                    fallback: selectedVersion.map { versionTitleText($0.displayLabel) }
                        ?? Text("Choose a version", comment: "Placeholder shown in Settings when no playback version is selected yet.")
                ),
                destination: .versions
            ) {
                Image(systemName: "film.stack")
                    .frame(width: providerMarkSize)
                    .settingsRowIcon()
            }
        }
        if !actions.isEmpty, hasServer || hasVersion {
            Divider().padding(.vertical, 4)
        }
        ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
            menuRowButton(id: "action.\(action.id)") {
                onPerformAction(action.id)
            } label: {
                Label(action.title, systemImage: action.systemImage)
                    .font(rowTitleFont)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private var serverRows: some View {
        ForEach(Array(sources.enumerated()), id: \.element.accountID) { index, source in
            let isOffline = offlineSourceAccountIDs.contains(source.accountID)
            if isOffline {
                offlineServerRow(source)
            } else {
                menuRowButton(id: "server.\(source.accountID)") {
                    onSelectSource(source.accountID)
                } label: {
                    serverRowLabel(source, isOffline: false)
                }
            }
        }
    }

    /// A non-selectable, greyed server row with an "Offline" tag, shown for a
    /// server whose alternate-source fetch failed (unreachable). It's rendered as
    /// plain (non-button) content so the tvOS focus engine skips it entirely — you
    /// can't land on or pick a server that can't load.
    @ViewBuilder
    private func offlineServerRow(_ source: MediaSourceRef) -> some View {
        serverRowLabel(source, isOffline: true)
            .padding(.horizontal, 16)
            .modifier(
                PlaybackSourceMenuRowHeight(
                    fixedHeight: nil,
                    verticalPadding: rowVerticalPadding
                )
            )
            .opacity(0.45)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(source.displayName), offline")
    }

    @ViewBuilder
    private func serverRowLabel(_ source: MediaSourceRef, isOffline: Bool) -> some View {
        HStack(spacing: 14) {
            if let provider = source.providerKind {
                ProviderBrandMark(
                    provider: provider,
                    size: providerMarkSize,
                    showsBackground: false
                )
            } else {
                Image(systemName: "server.rack")
                    .frame(width: providerMarkSize, height: providerMarkSize)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(source.displayName)
                    .font(rowTitleFont)
                if isOffline {
                    Text("Offline")
                        .font(rowDetailFont)
                        .settingsRowSecondary()
                } else if let subtitle = sourceSubtitle(source) {
                    Text(subtitle)
                        .font(rowDetailFont)
                        .settingsRowSecondary()
                }
            }
            Spacer(minLength: 12)
            if isOffline {
                Image(systemName: "exclamationmark.triangle")
                    .font(.headline)
            } else if source.accountID == selectedSourceID {
                Image(systemName: "checkmark")
                    .font(.headline.weight(.bold))
            }
        }
    }

    @ViewBuilder
    private var versionRows: some View {
        MediaVersionInventoryContent(versions: versions, loadVersions: loadVersions) { inventory in
            VStack(spacing: 12) {
                ForEach(inventory) { version in
                    let rowID = "version.\(version.id)"
                    MediaVersionChoiceButton(
                        presentation: .init(version, locale: locale),
                        isSelected: version.id == selectedVersionID,
                        isFocused: focusedRowID == rowID,
                        blockReason: version.selectionBlockReason
                    ) {
                        onSelectVersion(version.id)
                    }
                    .focused($focusedRowID, equals: rowID)
                    .disabled(version.selectionBlockReason != nil)
                    .accessibilityIdentifier(rowID)
                    .prefersDefaultFocus(rowID == initialRowID, in: panelFocusScope)
                }
            }
            .onAppear {
                if let selected = inventory.first(where: { $0.id == selectedVersionID })
                    ?? inventory.first {
                    focusedRowID = "version.\(selected.id)"
                    resetFocus(in: panelFocusScope)
                }
            }
        }
    }

    /// Renders a `MediaVersion` title: the joined technical facts (or provider
    /// name) verbatim when known, otherwise our own generic "Version" copy —
    /// kept as a real resource here rather than baked into a `String` so it
    /// translates like everything else.
    private func versionTitleText(_ displayLabel: String?) -> Text {
        if let displayLabel {
            return Text(verbatim: displayLabel)
        }
        return Text("Version", comment: "Generic label for a playback version/source with no distinguishing facts (resolution, edition, etc.) known.")
    }

    private func drillInRow<Detail: View, Icon: View>(
        id: String,
        title: LocalizedStringKey,
        detail: Detail,
        destination: PlaybackSourceMenuButtonPage,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        let iconView = icon()
        let category = Text(title)
            .font(rowCategoryFont)
            .textCase(.uppercase)
            .tracking(0.8)
            .settingsRowSecondary()
        let chevron = Image(systemName: "chevron.forward")
            .settingsRowSecondary()
        let stacksSummary = false
        return menuRowButton(id: id, fixedHeight: rootRowHeight) {
            navigate(to: destination)
        } label: {
            if stacksSummary {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        category
                        Spacer(minLength: 12)
                        chevron
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    }
                    detail
                        .font(rowTitleFont)
                }
                .multilineTextAlignment(.leading)
            } else {
                HStack(spacing: 14) {
                    iconView
                    VStack(alignment: .leading, spacing: 4) {
                        category
                        detail
                            .font(rowTitleFont)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 12)
                    chevron
                }
            }
        }
    }

    private func menuRowButton<Content: View>(
        id: String,
        fixedHeight: CGFloat? = nil,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Content
    ) -> some View {
        Button(action: action) {
            label()
                .padding(.horizontal, 16)
                .modifier(
                    PlaybackSourceMenuRowHeight(
                       fixedHeight: fixedHeight,
                       verticalPadding: rowVerticalPadding
                    )
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(SettingsFocusButtonStyle(size: .contained))
        .focused($focusedRowID, equals: id)
        .prefersDefaultFocus(id == initialRowID, in: panelFocusScope)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.primary.opacity(0.055))
        )
    }


    private var selectedSource: MediaSourceRef? {
        sources.first { $0.accountID == selectedSourceID } ?? sources.first
    }

    private var selectedVersion: MediaVersion? {
        versions.first { $0.id == selectedVersionID } ?? versions.first
    }

    private func sourceSubtitle(_ source: MediaSourceRef) -> String? {   // l10n:content — server/source detail from the provider
        var parts: [String] = []
        if let provider = source.providerKind?.displayName,
           provider.caseInsensitiveCompare(source.displayName) != .orderedSame {
            parts.append(provider)
        }
        if let account = source.accountName,
           account.caseInsensitiveCompare(source.displayName) != .orderedSame {
            parts.append(account)
        }
        if source.versions.count > 1 {
            parts.append("\(source.versions.count) versions")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func focusFirstRow() {
        // tvOS only: the focus engine needs an explicit landing row per page.
        // On iOS/iPadOS programmatically focusing a row inside the ScrollView
        // makes UIKit scroll that row into view mid-transition, which is what
        // made the selected server behave differently from its siblings.
        focusedRowID = initialRowID
        resetFocus(in: panelFocusScope)
    }

    private func navigate(to destination: PlaybackSourceMenuButtonPage) {
        withAnimation(.easeInOut(duration: 0.28)) {
            page = destination
        }
    }

    private var initialRowID: String? {
        switch page {
        case .root:
            if sources.count > 1 { return "root.servers" }
            if versions.count > 1 { return "root.versions" }
            return actions.first.map { "action.\($0.id)" }
        case .servers:
            let source = sources.first { $0.accountID == selectedSourceID } ?? sources.first
            return source.map { "server.\($0.accountID)" }
        case .versions:
            let version = versions.first { $0.id == selectedVersionID } ?? versions.first
            return version.map { "version.\($0.id)" }
        }
    }

    private var panelHeight: CGFloat {
        PlaybackSourceMenuMetrics.panelHeight(
            page: page,
            sourceCount: sources.count,
            versionCount: versions.count,
            actionCount: actions.count
        )
    }

    private var providerMarkSize: CGFloat {
        34
    }


    private var rowVerticalPadding: CGFloat {
        18
    }

    private var rootRowHeight: CGFloat? {
        82
    }

    private var rowTitleFont: Font {
        .system(size: 26, weight: .semibold)
    }

    private var rowDetailFont: Font {
        .system(size: 20)
    }

    private var rowCategoryFont: Font {
        .system(size: 14, weight: .semibold)
    }

}

private struct PlaybackSourceMenuVersionSummary: View {
    let version: MediaVersion?
    let fallback: Text

    var body: some View {
        fallback
    }
}


private struct PlaybackSourceMenuRowHeight: ViewModifier {
    let fixedHeight: CGFloat?
    let verticalPadding: CGFloat

    func body(content: Content) -> some View {
        if let fixedHeight {
            content.frame(height: fixedHeight)
        } else {
            content.padding(.vertical, verticalPadding)
        }
    }
}

// The generic button's nested type cannot be named in a non-generic panel.
enum PlaybackSourceMenuButtonPage: Hashable {
    case root
    case servers
    case versions
}



private enum PlaybackSourceMenuMetrics {
    static func panelWidth(for page: PlaybackSourceMenuButtonPage) -> CGFloat {
        page == .versions ? 800 : 620
    }

    static func panelHeight(
        page: PlaybackSourceMenuButtonPage,
        sourceCount: Int,
        versionCount: Int,
        actionCount: Int
    ) -> CGFloat {
        switch page {
        case .root:
            let optionCount = (sourceCount > 1 ? 1 : 0) + (versionCount > 1 ? 1 : 0)
            let rowCount = optionCount + actionCount
            let rowSpacing = CGFloat(max(rowCount - 1, 0)) * 8
            let dividerHeight: CGFloat = optionCount > 0 && actionCount > 0 ? 17 : 0
            let contentHeight = CGFloat(optionCount) * 82
                + CGFloat(actionCount) * 67
                + rowSpacing
                + dividerHeight
            return min(max(contentHeight + 28, 110), 700)
        case .servers:
            return min(max(CGFloat(sourceCount) * 104 + 94, 250), 700)
        case .versions:
            return min(max(CGFloat(versionCount) * 190 + 94, 360), 820)
        }
    }
}

#endif
